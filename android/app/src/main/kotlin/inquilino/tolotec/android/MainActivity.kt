package inquilino.tolotec.android

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (no FlutterActivity) es requisito de local_auth para
// poder mostrar el diálogo de huella/biometría.
class MainActivity : FlutterFragmentActivity()
