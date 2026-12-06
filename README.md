# FaceCheck para iOS

SDK nativo de Swift para [FaceCheck](https://facecheck.com.mx):
enrola un rostro de referencia, verifica una selfie contra él o contra el
retrato de una INE, y guía la captura con retos de movimiento.

```swift
try FaceCheck.initialize(FaceCheckConfig(apiKey: "lk_test_…", baseUrl: "…"))
let resultado = try await FaceCheck.verify(
    subjectId: "sub_ABCDEFGHIJ_abcdefghijklmnopqrstuv",
    camera: camara
)
print(resultado.verified)
```

## Qué hace y qué no

El SDK **captura**. Abre la cámara frontal, conduce los retos de vida, elige el
mejor cuadro y lo sube por HTTPS.

La comparación de rostros ocurre en el **servidor**. Aquí no hay modelos, ni
embeddings, ni umbrales: el paquete pesa lo que pesa porque no lleva nada de
eso. Tampoco firma credenciales — los grants de enrolamiento los firma tu
backend con un secreto que nunca debe llegar al dispositivo.

## Instalación

### Swift Package Manager

Swift Package Manager no tiene registro central: la versión **es** un tag de
git, así que se apunta al repositorio directamente.

```swift
dependencies: [
    .package(url: "https://github.com/baudelioandalon/facecheck-swift.git", from: "1.1.0")
]
```

Desde Xcode: **File › Add Package Dependencies** y pega esa URL.

### CocoaPods

```ruby
pod 'FaceCheck', '~> 1.1.0'
```

### Requisitos

| | |
|---|---|
| iOS | 15.0 o mayor |
| Swift | 6.0 (el SDK compila en modo de lenguaje Swift 6) |
| Dependencias | ninguna |

Tu app necesita declarar el uso de la cámara en `Info.plist`, o se cerrará al
empezar una sesión:

```xml
<key>NSCameraUsageDescription</key>
<string>Se usa la cámara para verificar tu identidad.</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>Se usa la ubicación para registrar dónde se validó tu identidad.</string>
```

## Uso

### Inicializar

Una sola vez, al arrancar la app. Llamarlo otra vez con una configuración
distinta lanza en lugar de reapuntar el SDK en silencio: dos configuraciones en
un proceso son dos llaves, y por tanto dos inquilinos o dos modos.

```swift
import FaceCheck

let config = try FaceCheckConfig(
    apiKey: "lk_test_tu_llave",
    baseUrl: "https://us-central1-facecheck-mx.cloudfunctions.net"
)
try FaceCheck.initialize(config)
```

El prefijo de la llave decide el modo: `lk_test_` es sandbox y `lk_live_` es
producción. Los datos de los dos modos están separados.

### Enrolar

```swift
let camara = makeCameraController(viewController: self)

let resultado = try await FaceCheck.enroll(
    subjectId: "sub_ABCDEFGHIJ_abcdefghijklmnopqrstuv",
    camera: camara,
    grant: grantDeTuBackend   // obligatorio con lk_live_
)

print(resultado.enrolled)
```

`grant` es un token corto que **tu backend** firma. Con llaves `lk_live_` es
obligatorio: sin él, cualquiera con la llave de la app podría enrolar su cara
contra el correo de otra persona.

El parámetro legado `ine` conserva compatibilidad con integraciones que solo
enviaban el frente. Para modelos E-J, reverso, OCR y recorte de firma, adjunta
el documento completo después del enrolamiento:

```swift
let preview = try await FaceCheck.validateIneFront(
    subjectId: subjectId,
    front: ineFrontData
)
guard preview.matched else { return }

let document = try IdentityDocument(front: ineFrontData, back: ineBackData)
let result = try await FaceCheck.attachIdentityDocument(
    subjectId: subjectId,
    document: document,
    location: freshExactLocation,
    grant: grantDeTuBackend
)

if let validated = result.identityDocument {
    let model = validated.model                // E, F, G, H, I, J o unknown
    let curp = validated.ocr.curp?.value
    let cic = validated.ocr.cic?.value         // String: conserva ceros
    let claveElector = validated.ocr.claveElector?.value
    // Muéstralos solo en una vista autenticada; nunca en logs ni analítica.
}
```

El servidor vuelve a validar el frente al recibir ambos lados; el preview no
sustituye la decisión final. La cámara hosted y la carga manual usan el mismo
pipeline. RapidOCR/PP-OCR ONNX corre dentro de FaceCheck, no en el dispositivo
ni en un proveedor OCR externo. Los campos inciertos son `nil`.

`signatureAvailable == true` solo indica que existe un recorte privado como
evidencia para una comparación futura. No autentica la firma ni expone sus
bytes, rutas o URLs. Los campos nuevos de `EnrollResult` son opcionales para
mantener compatibilidad con respuestas anteriores.

### Verificar

```swift
let resultado = try await FaceCheck.verify(subjectId: subjectId, camera: camara)

if resultado.verified {
    // adelante
} else {
    // no coincide; resultado trae el motivo
}
```

Un rostro que no coincide **no es un error**: regresa como `VerifyResult` con
`verified == false`. Los errores son la sesión fallida o la petición rechazada.

Para comparar contra la INE en lugar del enrolamiento:

```swift
try await FaceCheck.verify(subjectId: subjectId, camera: camara, compareWith: .ine)
```

## Identidad visual

La empresa configura su nombre, icono, mensaje y color canónicos en el portal.
El SDK los consulta con la API key y devuelve un `FaceCheckBranding` de solo
lectura:

```swift
let canonical = try await FaceCheck.branding()
let local = try await FaceCheck.branding(
    override: FaceCheckBrandingOverride(primaryColor: "#183B66")
)
```

El color también puede declararse como `brandingOverride` al construir
`FaceCheckConfig`. El override de llamada gana al de configuración, pero el
cambio **no escribe** en la base de datos, no sustituye nombre/icono/mensaje o
revisión y no modifica la verificación. Usa `refresh: true` para omitir la caché
en memoria; la caché normal caduca a los cinco minutos.

Contrato, expiración del icono y paleta:
[Identidad visual por aplicación](https://facecheck.com.mx/docs/branding).

## Identidad de compañía

`EnrollResult`, `VerifyResult` y los contratos hosted exponen `companyId` como
campo nullable de solo lectura (`String?`). Puede ser nil antes del primer pago
real; la app no lo envía ni lo modifica. El SDK no incluye métodos para listar, eliminar o administrar compañías: esas acciones pertenecen al portal, servicios y CLI autenticados.

### Compartir un enrolamiento web

Tu backend autenticado puede crear un enlace hosted de siete días. La app
decodifica el contrato seguro y lo entrega a `UIApplication.open` o a la hoja
de compartir:

```swift
let session = try JSONDecoder().decode(HostedEnrollmentSession.self, from: data)
if let url = session.shareURL {
    present(UIActivityViewController(activityItems: [url], applicationActivities: nil), animated: true)
}
```

El SDK no genera esta credencial ni recibe una llave de propietario. El enlace
es bearer y de un solo uso: no debe registrarse, persistirse ni reutilizarse
después de abrirlo o de `expiresAt`.

### Pintar la UI

La sesión emite estados que describen qué debe hacer la persona. Crea la
máquina antes de empezar para poder suscribirte **antes** del primer cuadro, y
que la pantalla no arranque vacía:

```swift
let maquina = try FaceCheck.makeChallengeMachine()

Task {
    for await estado in maquina.state.values {
        etiqueta.text = estado.instructionEs
        barra.progress = estado.progress
    }
}

let resultado = try await FaceCheck.verify(subjectId: subjectId, camera: camara, machine: maquina)
```

`instructionEs` cubre los seis estados —`idle`, `positioning`, `challengeActive`,
`capturing`, `done` y `failed`— con la línea que le toca ver a la persona. Si
prefieres tu propio texto puedes hacer `switch` sobre el estado, pero entonces
te toca actualizarlo cuando el SDK agregue estados.

En SwiftUI, `LivenessStateModel` hace lo mismo como `ObservableObject`:

```swift
@StateObject private var modelo = LivenessStateModel(maquina.state)
```

## Limitaciones

Esto es lo que el sistema **no** hace. Vale la pena leerlo antes de decidir
dónde ponerlo:

- **No hay anti-spoofing pasivo funcional.** `spoofScore` viaja siempre en
  `null`. Una foto impresa o una pantalla pueden pasar la comparación.
- **Los retos de vida son ayuda de captura, no un control de seguridad.**
  Corren en el dispositivo y el backend no los verifica: `livenessEnforced`
  siempre es `false`. Sirven para obtener un cuadro nítido y frontal, no para
  demostrar que hay una persona viva.
- **El canal INE es experimental.** Su umbral se calibró con una sola
  credencial real. Trátalo como señal, no como puerta.
- **No hay detección de deepfakes** ni certificación ISO/IEC 30107-3.

Los números medidos —EER de 1.83 % sobre 1,200 pares de LFW, umbrales de 0.60 y
0.64— están en [Umbrales y precisión](https://facecheck.com.mx/docs/umbrales).

## Documentación

- [Inicio rápido](https://facecheck.com.mx/docs)
- [Referencia del SDK](https://facecheck.com.mx/docs/sdk/referencia)
- [Retos de vida](https://facecheck.com.mx/docs/sdk/retos)
- [Grants de enrolamiento](https://facecheck.com.mx/docs/grants)
- [Errores comunes](https://facecheck.com.mx/docs/errores)

Para integrar desde la terminal —o para que lo haga un asistente de IA sin
navegador— existe el [CLI](https://facecheck.com.mx/docs/cli).

## Otras plataformas

| Plataforma | Paquete |
|---|---|
| Android | `org.borealnetwork:facecheck-android` |
| Android + iOS (KMP) | `org.borealnetwork:facecheck-kmp` |

## Licencia

Apache 2.0. Ver [LICENSE](LICENSE).
