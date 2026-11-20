import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The nearest [T] provided above [context], or null when none is. For
/// optional services (e.g. the CV, evidence and recommendation clients, which
/// are only provided when their URL is configured in .env).
T? readOptional<T>(BuildContext context) {
  try {
    return context.read<T>();
  } on ProviderNotFoundException {
    return null;
  }
}
