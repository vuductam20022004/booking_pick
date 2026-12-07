import 'dart:js_interop';

@JS('window.isSecureContext')
external bool? get _windowIsSecureContext;

bool get isWebSecureContext => _windowIsSecureContext ?? false;
