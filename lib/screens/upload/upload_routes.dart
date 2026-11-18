// Route names inside the upload flow, so steps can return to each other
// (decision AU). The flow's first step is `kUploadFlowRoute` in
// upload_flow.dart.

/// Set scale (Reference object). "Redraw reference line" returns here.
const String kSetScaleRoute = 'upload-set-scale';

/// Analyse (Step 4 of 4).
const String kAnalyseRoute = 'upload-analyse';
