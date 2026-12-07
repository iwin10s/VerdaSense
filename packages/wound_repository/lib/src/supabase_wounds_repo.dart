import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wound_repository/src/models/bbox.dart';
import 'package:wound_repository/src/models/inference_results.dart';
import 'package:wound_repository/src/models/wound.dart';
import 'package:wound_repository/src/wound_repo.dart';
import 'package:wound_repository/wound_repository.dart';

/// Signs a batch of storage paths (createSignedUrls); injectable for tests.
typedef SignPaths = Future<List<SignedUrl>> Function(List<String> paths, int expiresIn);

class SupabaseWoundsRepo implements WoundRepository {
  final SupabaseClient _supabase;
  final String bucketName = 'wound-images';

  /// Base URL for the external wound segmentation service (e.g. Hugging Face Space).
  /// This is injected from the app layer so it can be configured via `.env`.
  final String _baseUrl;

  // Derived URLs
  String get _uploadUrl => "$_baseUrl/gradio_api/upload";
  // API name confirmed via /gradio_api/info - space only exposes 'predict'
  String get _segmentationApiUrl => "$_baseUrl/gradio_api/call/predict";

  SupabaseWoundsRepo(
    this._supabase, {
    required String baseUrl,
    @visibleForTesting SignPaths? signPaths,
  })  : _baseUrl = baseUrl,
        _signPathsOverride = signPaths;

  final SignPaths? _signPathsOverride;

  /// Most paths per batch signing request.
  static const int signBatchSize = 100;

  /// How long signed links last (unchanged: 7 days).
  static const int signedUrlSeconds = 60 * 60 * 24 * 7;

  // ---- Temporary debug hooks (release checklist → Performance). Set only in
  // debug builds by lib/diagnostics/perf_log.dart; removed in the cleanup step.

  /// Told about every signing request: which method, how many files.
  static void Function(String op, int files)? debugOnSign;

  /// A getWounds() stream was opened.
  static void Function()? debugOnWoundsSubscribed;

  /// A getWounds() update finished signing ([checks] in it).
  static void Function(int checks)? debugOnWoundsEmitted;

  /// One signed link (one request).
  Future<String> _signOne(String op, String path) {
    debugOnSign?.call(op, 1);
    return _supabase.storage.from(bucketName).createSignedUrl(path, signedUrlSeconds);
  }

  /// Storage path of [layer] for check [imageName] of [userId].
  static String layerPath(String userId, String imageName, WoundLayer layer) => switch (layer) {
        WoundLayer.photo => '$userId/original_wound/$imageName',
        WoundLayer.outline => '$userId/overlay_wound/${imageName}_overlay.webp',
        WoundLayer.tissueMap => '$userId/tissue_classification/${imageName}_tissue.webp',
        WoundLayer.mask => '$userId/segmentation_mask/${imageName}_mask.webp',
      };

  /// Pairs batch results with the requested paths. A result without a
  /// `token=` is a missing file: storage_client 2.4.1 turns the server's
  /// `signedURL: null` into "…null" instead of reporting it.
  @visibleForTesting
  static Map<String, String?> mapSignedUrls(List<String> requested, List<SignedUrl> results) {
    final byPath = {for (final r in results) if (r.path.isNotEmpty) r.path: r.signedUrl};
    final sameOrder = results.length == requested.length;
    return {
      for (var i = 0; i < requested.length; i++)
        requested[i]: _usable(byPath[requested[i]] ?? (sameOrder && results[i].path.isEmpty ? results[i].signedUrl : null)),
    };
  }

  static String? _usable(String? url) => (url != null && url.contains('token=')) ? url : null;

  Future<List<SignedUrl>> _signBatch(List<String> paths) =>
      (_signPathsOverride ?? _supabase.storage.from(bucketName).createSignedUrls)(paths, signedUrlSeconds);

  /// Signs [paths] in batches of [signBatchSize], all at once. Path → link,
  /// or null when the file is missing or its batch failed.
  Future<Map<String, String?>> _signAll(String op, Iterable<String> paths) async {
    final unique = paths.toSet().toList();
    if (unique.isEmpty) return const {};
    final batches = [
      for (var i = 0; i < unique.length; i += signBatchSize)
        unique.sublist(i, i + signBatchSize > unique.length ? unique.length : i + signBatchSize),
    ];
    final maps = await Future.wait(batches.map((batch) async {
      debugOnSign?.call(op, batch.length);
      try {
        return mapSignedUrls(batch, await _signBatch(batch));
      } catch (e) {
        log('SupabaseWoundsRepo: signing ${batch.length} files failed ($op): $e');
        return {for (final p in batch) p: null};
      }
    }));
    return {for (final m in maps) ...m};
  }

  /// [check] with [layers] taken from [urls] (missing → null; a missing
  /// photo is '' as before). Other fields are unchanged.
  static WoundImageModel _withLayers(WoundImageModel check, Set<WoundLayer> layers, Map<String, String?> urls) {
    String? url(WoundLayer l) => urls[layerPath(check.userId, check.originalImageName, l)];
    return WoundImageModel(
      id: check.id,
      userId: check.userId,
      imageUrl: layers.contains(WoundLayer.photo) ? (url(WoundLayer.photo) ?? '') : check.imageUrl,
      overlayUrl: layers.contains(WoundLayer.outline) ? url(WoundLayer.outline) : check.overlayUrl,
      tissueUrl: layers.contains(WoundLayer.tissueMap) ? url(WoundLayer.tissueMap) : check.tissueUrl,
      maskUrl: layers.contains(WoundLayer.mask) ? url(WoundLayer.mask) : check.maskUrl,
      originalImageName: check.originalImageName,
      boxes: check.boxes,
      createdAt: check.createdAt,
      woundType: check.woundType,
      pixelsPerCm: check.pixelsPerCm,
      tissueComposition: check.tissueComposition,
    );
  }

  @override
  Future<List<WoundImageModel>> signLayers(List<WoundImageModel> checks, Set<WoundLayer> layers) async {
    if (checks.isEmpty || layers.isEmpty) return List.of(checks);
    final urls = await _signAll('signLayers', [
      for (final c in checks)
        for (final l in layers) layerPath(c.userId, c.originalImageName, l),
    ]);
    return [for (final c in checks) _withLayers(c, layers, urls)];
  }

  /// Wound rows → checks with [layers] signed in one batch. Unreadable rows
  /// are skipped (logged), as before.
  @visibleForTesting
  Future<List<WoundImageModel>> checksFromRecords(
    List<Map<String, dynamic>> records, {
    Set<WoundLayer> layers = const {WoundLayer.photo},
    String op = 'getWounds',
  }) async {
    final checks = <WoundImageModel>[];
    for (final rec in records) {
      try {
        final entity = WoundImageEntity.fromDocument(Map<String, dynamic>.from(rec));
        checks.add(WoundImageModel(
          id: entity.id,
          userId: entity.userId,
          imageUrl: '',
          originalImageName: entity.imageUrl,
          boxes: entity.boxes.map((be) => BoundingBoxModel.fromEntity(be)).toList(),
          createdAt: entity.createdAt,
          woundType: entity.woundType,
          pixelsPerCm: entity.pixelsPerCm,
          tissueComposition: entity.tissueComposition,
        ));
      } catch (e, st) {
        log('Error parsing wound record: $e\n$st');
      }
    }
    if (checks.isEmpty) return checks;
    final urls = await _signAll(op, [
      for (final c in checks)
        for (final l in layers) layerPath(c.userId, c.originalImageName, l),
    ]);
    return [for (final c in checks) _withLayers(c, layers, urls)];
  }

  @override
  Future<void> saveWoundWithResults({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async {
    await _saveCheck(
      originalImageFile: originalImageFile,
      imageName: imageName,
      boxes: boxes,
      inference: inference,
      pixelsPerCm: pixelsPerCm,
      woundType: woundType,
      returnId: false,
    );
  }

  @override
  Future<String> saveWoundCheck({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async {
    final id = await _saveCheck(
      originalImageFile: originalImageFile,
      imageName: imageName,
      boxes: boxes,
      inference: inference,
      pixelsPerCm: pixelsPerCm,
      woundType: woundType,
      returnId: true,
    );
    return id!;
  }

  static const _assessments = 'time_assessments';

  @override
  Future<TimeAssessmentRecord> saveTimeAssessment(TimeAssessmentRecord record) async {
    final userId = _supabase.auth.currentUser!.id;
    try {
      final row = await _supabase.from(_assessments).insert(record.toInsertRow(userId: userId)).select().single();
      return TimeAssessmentRecord.fromRow(row);
    } on PostgrestException catch (e) {
      // 23505: this check already has an assessment (an earlier attempt was
      // stored but its reply was lost). Return the stored one, never a second.
      if (e.code == '23505') {
        final stored = await getTimeAssessment(record.woundId);
        if (stored != null) return stored;
      }
      log('SupabaseWoundsRepo: saving the assessment failed (${e.code})');
      rethrow;
    }
  }

  @override
  Future<TimeAssessmentRecord?> getTimeAssessment(String woundId) async {
    final row = await _supabase
        .from(_assessments)
        .select()
        .eq('wound_id', TimeAssessmentRecord.woundIdValue(woundId))
        .maybeSingle();
    return row == null ? null : TimeAssessmentRecord.fromRow(row);
  }

  Future<String?> _saveCheck({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
    required bool returnId,
  }) async {
    try {
      final userId = _supabase.auth.currentUser!.id;
      final folder = userId;

      // Define paths
      final originalPath = '$folder/original_wound/$imageName';
      final overlayPath = '$folder/overlay_wound/${imageName}_overlay.webp';
      final maskPath = '$folder/segmentation_mask/${imageName}_mask.webp';
      final tissuePath = '$folder/tissue_classification/${imageName}_tissue.webp';

      // Define paths
      final paths = {
        'original_wound': originalPath,
        'overlay_wound': overlayPath,
        'segmentation_mask': maskPath,
        'tissue_classification': tissuePath,
      };

      // Upload all 4 files in parallel to Storage
      await Future.wait([
        _supabase.storage.from(bucketName).upload(
              paths['original_wound']!,
              originalImageFile,
              fileOptions: const FileOptions(upsert: true),
            ),
        _supabase.storage.from(bucketName).uploadBinary(
              paths['overlay_wound']!,
              inference.overlayBytes,
              fileOptions: const FileOptions(contentType: 'image/webp', upsert: true),
            ),
        _supabase.storage.from(bucketName).uploadBinary(
              paths['segmentation_mask']!,
              inference.maskBytes,
              fileOptions: const FileOptions(contentType: 'image/webp', upsert: true),
            ),
        _supabase.storage.from(bucketName).uploadBinary(
              paths['tissue_classification']!,
              inference.tissueBytes,
              fileOptions: const FileOptions(contentType: 'image/webp', upsert: true),
            ),
      ]);

      // Save Metadata to DB
      final woundEntity = WoundImageEntity(
        userId: userId,
        imageUrl: imageName, // We use the base name as the reference
        boxes: boxes.map((b) => b.toEntity()).toList(),
        pixelsPerCm: pixelsPerCm,
        woundType: woundType ?? 'Default Wound', // Use 'Default Wound' if not provided
        tissueComposition: inference.tissueComposition,
      );
      String? id;
      if (returnId) {
        final row = await _supabase.from('wounds').insert(woundEntity.toDocument()).select('id').single();
        id = row['id']?.toString();
        if (id == null) throw StateError('The saved check has no id.');
      } else {
        await _supabase.from('wounds').insert(woundEntity.toDocument());
      }

      log('Successfully saved wound and inference results to backend');
      return id;
    } catch (e, st) {
      log('Error saving complete wound data: $e\n$st');
      rethrow;
    }
  }
  
  @override
  Stream<List<WoundImageModel>> getWounds() {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      log('Warning: getWounds called with no user logged in.');
      return Stream.value([]);
    }
    final userId = user.id;
    debugOnWoundsSubscribed?.call();

    // Subscribe to realtime changes on the wounds table filtered by userId
    final realtime = _supabase
      .from('wounds')
      .stream(primaryKey: ['id'])
      .eq('user_id', userId)
      .order('created_at', ascending: false);

    // Each update: the photo link only, all checks in one batch (decision:
    // release checklist → Performance). Other layers via signLayers.
    return realtime.asyncMap((records) async {
      final results = await checksFromRecords([for (final r in records) Map<String, dynamic>.from(r as Map)]);
      debugOnWoundsEmitted?.call(results.length);
      return results;
    });
  }

  @override
  Future<void> updateBoundingBoxes({required String woundId, required List<BoundingBoxModel> boxes}) {
    // TODO: implement updateBoundingBoxes
    throw UnimplementedError();
  }

  @override
  Future<void> deleteWound(String woundId) {
    // TODO: implement deleteWound
    throw UnimplementedError();
  }

  @override
  Future<InferenceResult> getSegmentationMask({
    required File imageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
  }) async {
    try {
      // Upload the file to inference server and get the internal path
      final gradioFilePath = await _uploadToGradio(imageFile);

      // Prepare bounding box input (COCO --> Pascal VOC)
      final bboxesPascal = _convertToPascalVoc(boxes);
      final bboxesJsonString = jsonEncode(bboxesPascal);

      final imagePayload = {
        "path": gradioFilePath,
        "meta": {"_type": "gradio.FileData"}
      };

      final payload = jsonEncode({
        "data": [
          imagePayload,          // Input 1: Base64 string directly
          bboxesJsonString       // Input 2: Bounding boxes (as a JSON string literal)
        ]
      });
      log("Final payload: $payload");

      // Step 1: Call the segmentation API to get the event ID (first time)
      final initialResponse = await http.post(
        Uri.parse(_segmentationApiUrl),
        headers: {'Content-Type': 'application/json'},
        body: payload,
      ).timeout(
        const Duration(minutes: 3),
        onTimeout: () => throw TimeoutException('The analysis server did not respond. Please try again.'),
      );

      // Check the response before trying to decode it as JSON
      if (initialResponse.statusCode != 200) {
        throw Exception('Segmentation API rejected request (Status ${initialResponse.statusCode}):\n${initialResponse.body}');
      }

      final initialResult = jsonDecode(initialResponse.body);
      final eventID = initialResult['event_id'];

      if (eventID == null) {
        throw Exception('Failed to retrieve event ID for segmentation. Body: ${initialResponse.body}');
      }
      
      // log('SupabaseWoundsRepo: Event ID received: $eventID. Listening for results...');

      // Step 3: Stream the SSE response
      final sseClient = http.Client();
      try {
        final resultUrl = '$_segmentationApiUrl/$eventID';
        final sseRequest = http.Request('GET', Uri.parse(resultUrl));
        final sseStreamed = await sseClient.send(sseRequest);

        if (sseStreamed.statusCode != 200) {
          final body = await sseStreamed.stream.bytesToString();
          throw Exception('Segmentation SSE API failed (${sseStreamed.statusCode}): $body');
        }

        final buffer = StringBuffer();
        List<dynamic>? result;

        await for (final chunk in sseStreamed.stream.transform(utf8.decoder).timeout(const Duration(minutes: 3))) {
          buffer.write(chunk);
          final lines = buffer.toString().split('\n');
          for (int i = lines.length - 1; i >= 0; i--) {
            final line = lines[i].trim();
            if (!line.startsWith('data:')) continue;

            final jsonString = line.replaceFirst('data:', '').trim();
            if (jsonString == 'null' || jsonString.isEmpty) break;

            try {
              final parsed = jsonDecode(jsonString);
              if (parsed is List && parsed.length >= 4) {
                result = parsed;
              }
            } catch (_) {}
            break; 
          }
          if (result != null) break;
        }

        if (result == null) {
          // log('SupabaseWoundsRepo: SSE finished without "complete" event. Full body: ${buffer.toString()}');
          throw Exception('No complete result found in Gradio SSE response.');
        }

        // log('SupabaseWoundsRepo: Step 3 - AI processing complete. Parsing URLs...');

        final result_0 = result[0]; // confidence scores
        final result_1 = result[1]; // wound overlay
        final result_2 = result[2]; // segmentation mask
        final result_3 = result[3]; // kmeans / tissue overlay
        // Optional 5th output: tissue_stats (null when no wound is found)
        final tissueComposition =
            result.length > 4 ? TissueComposition.tryParse(result[4]) : null;

        // Validate confidence
        bool hasValidWound = false;
        List<double> allScores = [];
        try {
          if (result_0 is Map && result_0.containsKey('confidences')) {
            final confidencesList = result_0['confidences'] as List<dynamic>;
            for (var item in confidencesList) {
              final score = (item['confidence'] as num).toDouble();
              allScores.add(score);
              if (score > 0.80) hasValidWound = true;
            }
          }
        } catch (e) {
          // log('SupabaseWoundsRepo: Error parsing confidence: $e');
        }

        if (!hasValidWound) {
          throw Exception('No wound detected (Confidence too low). Try adjusting the box.');
        }

        // Extract paths and construct URLs
        final overlayPath = result_1 is Map ? result_1['path'] as String? : null;
        final maskPath    = result_2 is Map ? result_2['path'] as String? : null;
        final tissuePath  = result_3 is Map ? result_3['path'] as String? : null;
        
        final overlayGradioUrl = result_1 is Map ? result_1['url'] as String? : null;
        final maskGradioUrl    = result_2 is Map ? result_2['url'] as String? : null;
        final tissueGradioUrl  = result_3 is Map ? result_3['url'] as String? : null;

        if (overlayPath == null || maskPath == null || tissuePath == null) {
          throw Exception('Gradio returned missing image paths.');
        }

        final overlayUrl = "$_baseUrl/file=$overlayPath";
        final maskUrl    = "$_baseUrl/file=$maskPath";
        final tissueUrl  = "$_baseUrl/file=$tissuePath";

        // log('SupabaseWoundsRepo: Step 4 - Downloading result images...');
        final resps = await Future.wait([
          _fetchGradioImageWithRetry(overlayUrl, 'overlay', client: sseClient, backupUrl: overlayGradioUrl),
          _fetchGradioImageWithRetry(maskUrl,    'mask',    client: sseClient, backupUrl: maskGradioUrl),
          _fetchGradioImageWithRetry(tissueUrl,  'tissue',  client: sseClient, backupUrl: tissueGradioUrl),
        ]);

        // log('SupabaseWoundsRepo: All result images downloaded successfully.');

        return InferenceResult(
          overlayBytes: resps[0].bodyBytes,
          maskBytes: resps[1].bodyBytes,
          tissueBytes: resps[2].bodyBytes,
          scores: allScores,
          tissueComposition: tissueComposition,
        );
      } finally {
        sseClient.close(); // Always release the HTTP client
      }
    } catch (e, st) {
      log('Error fetching segmentation mask: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<String?> getOverlayUrl(String imageName) async {
    try {
      final userId = _supabase.auth.currentUser!.id;
      final overlayFileName = '${imageName}_overlay.webp';
      final overlayPath = '$userId/overlay_wound/$overlayFileName';

      // print('SupabaseWoundsRepo: Fetching overlay from path: $overlayPath');

      final signedUrl = await _signOne('getOverlayUrl', overlayPath);

      return signedUrl;
    } catch (e, st) {
      log('SupabaseWoundsRepo: Error getting overlay URL for $imageName: $e\n$st');
      return null;
    }
  }

  @override
  Future<String?> getMaskUrl(String imageName) async {
    try {
      final userId = _supabase.auth.currentUser!.id;
      final maskFileName = '${imageName}_mask.webp';
      final maskPath = '$userId/segmentation_mask/$maskFileName';


      final signedUrl = await _signOne('getMaskUrl', maskPath);

      return signedUrl;
    } catch (e, st) {
      log('SupabaseWoundsRepo: Error getting mask URL for $imageName: $e\n$st');
      return null;
    }
  }

  @override
  Future<String?> getTissueUrl(String imageName) async {
    try{
      final userId = _supabase.auth.currentUser!.id;
      final tissueFileName = '${imageName}_tissue.webp';
      final tissuePath = '$userId/tissue_classification/$tissueFileName';

      // print('SupabaseWoundsRepo: Fetching tissue from path: $tissuePath');

      final signedUrl = await _signOne('getTissueUrl', tissuePath);

      return signedUrl;
    } catch (e, st) {
      log('SupabaseWoundsRepo: Error getting tissue URL for $imageName: $e\n$st');
      return null;
    }
  }

  @override
  Future<WoundComparisonModel> saveComparison({
    required String previousImageName,
    required String currentImageName,
    required DateTime? previousDate,
    required DateTime? currentDate,
    required double sizeChangePct,
    Uint8List? overlayBytes,
  }) async {
    try {
      final userId = _supabase.auth.currentUser!.id;

      String? overlayPath;

      if (overlayBytes != null && overlayBytes.isNotEmpty) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final fileName =
            '${previousImageName}_${currentImageName}_${timestamp}_overlay_mask.png';
        overlayPath = '$userId/overlay_mask/$fileName';

        await _supabase.storage.from(bucketName).uploadBinary(
              overlayPath,
              overlayBytes,
              fileOptions: const FileOptions(
                cacheControl: '3600',
                upsert: false,
              ),
            );
      }

      final response = await _supabase.from('wound_comparisons').insert({
        'user_id': userId,
        'wound_a_image_name': previousImageName,
        'wound_b_image_name': currentImageName,
        'previous_date': previousDate?.toIso8601String(),
        'current_date': currentDate?.toIso8601String(),
        'size_change_pct': sizeChangePct,
        'overlay_path': overlayPath,
      })
      .select()   // Tells Supabase to return the inserted row
      .single();  // Returns a Map instead of List

      return WoundComparisonModel.fromDocument(response);   // Return the saved model
    } catch (e, st) {
      log('Error saving comparison: $e\n$st');
      rethrow;
    }
  }

  @override
  Stream<List<WoundComparisonModel>> getComparisons() {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      log('Warning: getComparisons called with no user logged in.');
      return Stream.value([]);
    }
    final userId = user.id;

    final realtime = _supabase
        .from('wound_comparisons')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return realtime.asyncMap((records) async {
      final models = <WoundComparisonModel>[];
      for (final rec in records) {
        try {
          models.add(WoundComparisonModel.fromDocument(Map<String, dynamic>.from(rec as Map)));
        } catch (e, st) {
          log('Error parsing comparison record: $e\n$st');
        }
      }
      // Every saved overlay in one batch; a missing one is just null.
      final urls = await _signAll('getComparisons', [
        for (final m in models)
          if (m.overlayPath != null && m.overlayPath!.isNotEmpty) m.overlayPath!,
      ]);
      return [
        for (final model in models)
          WoundComparisonModel(
            id: model.id,
            userId: model.userId,
            woundAImageName: model.woundAImageName,
            woundBImageName: model.woundBImageName,
            previousDate: model.previousDate,
            currentDate: model.currentDate,
            sizeChangePct: model.sizeChangePct,
            overlayPath: model.overlayPath,
            overlayUrl: model.overlayPath == null ? null : urls[model.overlayPath],
            createdAt: model.createdAt,
          ),
      ];
    });
  }

  @override
  Stream<List<DoctorNote>> watchDoctorNotes() {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      log('Warning: watchDoctorNotes called with no user logged in.');
      return Stream.value([]);
    }

    // RLS ("doctor_notes: patient reads own") limits rows to this patient;
    // the filter keeps the realtime channel to the same rows.
    final realtime = _supabase
        .from('doctor_notes')
        .stream(primaryKey: ['id'])
        .eq('patient_id', user.id)
        .order('created_at', ascending: false);

    return realtime.asyncMap((records) async {
      final rows = [for (final r in records) Map<String, dynamic>.from(r as Map)];
      return DoctorNote.fromRecords(rows, await _doctorNames(DoctorNote.doctorIdsOf(rows)));
    });
  }

  /// Display names of [ids] (`doctors`, readable by every signed-in user).
  /// A failed lookup gives no names: the notes still show, without a name.
  Future<Map<String, String>> _doctorNames(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    try {
      final rows = await _supabase.from('doctors').select('user_id, display_name').inFilter('user_id', ids.toList());
      return {
        for (final r in rows)
          if (r['user_id'] != null && r['display_name'] != null) r['user_id'].toString(): r['display_name'].toString(),
      };
    } catch (e, st) {
      log('Error loading doctor names: $e\n$st');
      return const {};
    }
  }

  @override
  Future<List<WoundImageModel>> getWoundsByImageNames(List<String> imageNames) async {
    try {
      final userId = _supabase.auth.currentUser!.id;
      if (imageNames.isEmpty) return [];
      // One query for all names, then every layer in one batch (a saved
      // comparison shows outlines and tissue maps).
      final rows = await _supabase.from('wounds').select().eq('user_id', userId).inFilter('image_url', imageNames);
      return checksFromRecords(
        [for (final r in rows) Map<String, dynamic>.from(r)],
        layers: WoundLayer.values.toSet(),
        op: 'getWoundsByImageNames',
      );
    } catch (e, st) {
      log('Error getting wounds by image names: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<String?> getOverlayMaskUrl(String overlayPath) async {
    try {
      final signedUrl = await _signOne('getOverlayMaskUrl', overlayPath);
      return signedUrl;
    } catch (e) {
      log('Error getting overlay mask URL for $overlayPath: $e');
      return null;
    }
  }

  /// Fetches an image from a Gradio file URL with retry logic.
  ///
  /// Pass [client] to reuse the same HTTP client that is holding the active
  /// SSE connection — this keeps Gradio's temp files alive on the server while
  /// we download them.  If [client] is null a one-shot request is made.
  Future<http.Response> _fetchGradioImageWithRetry(
    String url,
    String label, {
    int maxRetries = 3,
    http.Client? client,
    String? backupUrl,
  }) async {
    // We will try 3 different URL formats across the retries:
    // 1. Our constructed URL (baseUrl/file=path)
    // 2. The backup URL (if provided by Gradio)
    // 3. A secondary construction (baseUrl/gradio_api/file=path)
    
    final List<String> urlsToTry = [url];
    if (backupUrl != null) urlsToTry.add(backupUrl);
    
    // Try construction #3 (with /gradio_api/ prefix)
    if (url.contains('/file=')) {
      urlsToTry.add(url.replaceFirst('/file=', '/gradio_api/file='));
    }

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        // Cycle through the available URL formats
        final currentUrl = urlsToTry[(attempt - 1) % urlsToTry.length];
        
        log('SupabaseWoundsRepo: [$label] Attempt $attempt using URL: $currentUrl');

        final http.Response resp;
        if (client != null) {
          resp = await client.get(Uri.parse(currentUrl));
        } else {
          resp = await http.get(Uri.parse(currentUrl));
        }
        
        final contentType = resp.headers['content-type'] ?? '';

        if (resp.statusCode == 200 && contentType.startsWith('image/')) {
          log('SupabaseWoundsRepo: [$label] SUCCESS on attempt $attempt');
          return resp;
        }

        // If it's not an image, it's likely an HTML 404/Error page
        final bodySnippet = resp.body.length > 500 
            ? '${resp.body.substring(0, 500)}...' 
            : resp.body;
        
        log(
          'SupabaseWoundsRepo: [$label] Attempt $attempt FAILED '
          '(status=${resp.statusCode}, type=$contentType). '
          'Body starts with: $bodySnippet',
        );
      } catch (e) {
        log('SupabaseWoundsRepo: [$label] Network error on attempt $attempt: $e');
      }

      if (attempt < maxRetries) {
        log('SupabaseWoundsRepo: [$label] Waiting ${attempt}s before next retry...');
        await Future.delayed(Duration(seconds: attempt));
      }
    }

    throw Exception('Failed to fetch $label image after $maxRetries attempts. Please check terminal logs for error bodies.');
  }

  // Helper function to convert COCO (x,y,w,h) to Pascal VOC (x1, y1, x2, y2)
  List<List<double>> _convertToPascalVoc(List<BoundingBoxModel> boxes) {
    return boxes.map((box) {
      return [
        box.x,
        box.y,
        box.x + box.width,
        box.y + box.height,
      ]; // [x1, y1, x2, y2]
    }).toList();
  }

  Future<String> _uploadToGradio(File file) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_uploadUrl));
      request.files.add(await http.MultipartFile.fromPath(
        'files',
        file.path,
      ));

      final response = await request.send().timeout(
        const Duration(minutes: 3),
        onTimeout: () => throw TimeoutException('Image upload timed out. The server may be unavailable.'),
      );
      final respBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final json = jsonDecode(respBody);
        return json[0] as String;
      } else {
        log('SupabaseWoundsRepo: Gradio upload failed (${response.statusCode}): $respBody');
        throw Exception('Gradio upload failed: $respBody');
      }
    } catch (e) {
      log('SupabaseWoundsRepo: Error during Gradio upload: $e');
      rethrow;
    }
  }

  @override
  Future<List<String>> getWoundCategories() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return [];

      final response = await _supabase
          .from('wounds')
          .select('wound_type')
          .eq('user_id', userId);
      
      final List<dynamic> data = response as List<dynamic>;
      final Set<String> categories = {};
      for (var row in data) {
        if (row['wound_type'] != null) {
          categories.add(row['wound_type'] as String);
        }
      }
      
      return categories.toList()..sort();
    } catch (e) {
      log('SupabaseWoundsRepo: Error fetching wound categories: $e');
      return [];
    }
  }
}
