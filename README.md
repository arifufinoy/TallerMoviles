# Fitness Tracker v2: Pigeon + plugins + Supabase

App Flutter para Android:

- autenticación con huella,
- contador de pasos,
- ruta GPS,
- **detector de actividad con aviso por voz y detección de caídas** (reto),
- **historial de actividad física en la nube (CRUD con Supabase)**.

Interfaz con **claymorfismo**.

| Versión | Qué cambió |
|---|---|
| v1 (Taller 13) | Platform Channels escritos a mano (MethodChannel / EventChannel) |
| **v2** | **Pigeon** para la biometría, **geolocator** para GPS, **sensors_plus** para el acelerómetro, **CRUD en Supabase**, sensores recalibrados con datos reales, rediseño clay |

---

## 1. Puesta en marcha

Doble clic en **`configurar_proyecto.bat`**, o a mano:

```bash
cd fitness_tracker
flutter create --org com.tuinstituto --project-name fitness_tracker --platforms android .
flutter pub get
dart run pigeon --input pigeons/device_api.dart   # genera el código Pigeon
flutter analyze
flutter test
flutter run                     # o: flutter build apk --release
```

`flutter create .` solo crea los archivos que faltan y no sobrescribe los del
proyecto. Pigeon genera dos archivos que también se suben al repositorio:

- `lib/core/platform/device_api.g.dart`
- `android/app/src/main/kotlin/com/tuinstituto/fitness_tracker/DeviceApi.g.kt`

Requisitos de Android: **SDK Platform 37** (lo exige `permission_handler`) y
licencias aceptadas (`flutter doctor --android-licenses`).

---

## 2. De Platform Channels a Pigeon y plugins

| Funcionalidad | v1 (Taller 13) | v2 | Archivos |
|---|---|---|---|
| Biometría | `MethodChannel('…/biometric')` + `invokeMethod('authenticate')` | **Pigeon** (`BiometricHostApi`) | `pigeons/device_api.dart`, `MainActivity.kt`, `biometric_datasource.dart` |
| GPS | `MethodChannel` + `EventChannel` + `LocationManager` en Kotlin | **geolocator** | `gps_datasource.dart`, `tracking_cubit.dart` |
| Acelerómetro | `EventChannel` + `SensorEventListener` en Kotlin | **sensors_plus** | `core/sensors/*` |
| Pantalla encendida (reto) | `MethodChannel('…/screen')` | **Pigeon** (`ScreenHostApi`) | `screen_service.dart` |

`MainActivity.kt` pasó de unas 400 líneas con tres canales a solo implementar
las dos interfaces que genera Pigeon.

### ¿Por qué Pigeon para la biometría?

Con `MethodChannel` el nombre del método (`'authenticate'`) y los datos
(`bool`, `Map`) son strings y `dynamic`. Si Dart y Kotlin no coinciden, el
error aparece **en ejecución**. Pigeon genera, a partir de una definición en
Dart, el código de **ambos lados** con tipos:

```dart
// pigeons/device_api.dart
enum BiometricStatus { available, noHardware, notEnrolled, unavailable }
class BiometricResult { bool success; String message; }

@HostApi()
abstract class BiometricHostApi {
  BiometricStatus checkBiometricSupport();
  @async
  BiometricResult authenticate(String title, String subtitle);
}
```

- En Kotlin, `@async` se convierte en una función **`suspend`**.
  `MainActivity` convierte los callbacks de `BiometricPrompt` en un único
  resultado con `suspendCancellableCoroutine` (por eso se añade
  `kotlinx-coroutines-android`).
- El `enum` tipado permite mensajes concretos, por ejemplo
  *"No hay huellas registradas"*, en lugar de un `false` genérico.
- Si cambias la definición y regeneras, el compilador obliga a actualizar
  Kotlin y Dart.

La biometría se queda con código nativo propio (Pigeon) porque el ejercicio lo
pide así. Para GPS y sensores existen plugins maduros que ya resuelven
permisos, ciclo de vida y streams, así que no tiene sentido mantener ese
código nativo.

---

## 3. Ajuste de sensores (datos de la prueba en campo)

Resultados de la prueba de la v1:

| Problema observado | Causa | Corrección v2 |
|---|---|---|
| **20 pasos reales → 40–50 contados** | El método del taller contaba cada cruce de 12 m/s². Cada pisada genera varios cruces (golpe del talón, rebote, impulso de la punta ~200 ms después, vibración). | Nuevo `StepDetector` (abajo) |
| **Decía "caminando" sin caminar** | Mover o girar el teléfono en la mano supera la desviación estándar de 1.0 m/s², y solo se miraba la intensidad | Se exige **ritmo de pasos**: ≥ 3 pasos en 2 s |
| **La caída no se detectaba** | (1) Muchos teléfonos recortan el acelerómetro a ±2 g o ±4 g y el pico nunca llegaba a 2.5 g. (2) Al acomodarse en el suelo, la regla de "reposo" fallaba. | Impacto 1.8 g, ruta por **caída libre**, ángulo 35°, reposo 3.0 m/s², y el motivo del descarte en pantalla |

### 3.1 `StepDetector` (`lib/core/sensors/step_detector.dart`)

1. **Filtro pasa-bajos** (media móvil exponencial, α = 0.4, corte ≈ 5 Hz)
   sobre |a|. Quita el ruido del sensor.
2. **Umbral dinámico con histéresis**: se compara contra una línea base lenta
   que sigue a la gravedad, no contra un 12 fijo. Un paso cuenta cuando la
   señal supera la base en 0.8 m/s². No se puede contar otro hasta que la
   señal vuelva por debajo de la base (−0.2 m/s²).
3. **Periodo refractario de 300 ms** (máximo 200 pasos/min). El impulso de la
   punta llega ~200 ms después del talón y ya no se cuenta como otro paso.

Validación con pisadas sintéticas realistas (talón + rebote + punta + ruido),
ejecutando el código real:

| Caso | Método v1 | **StepDetector v2** |
|---|---|---|
| 20 pasos, bolsillo | 38 | **22** |
| 20 pasos suaves, en la mano | — | **21** |
| 30 pasos corriendo | — | **28** |
| Teléfono quieto | 0 | **0** |

También se probó un periodo refractario adaptativo. Se descartó porque perdía
pasos a ritmo normal (2 pasos/s).

### 3.2 Clasificación con cadencia

| Estado | Regla |
|---|---|
| Quieto | std < **1.2** m/s² **o** < **3 pasos en 2 s** |
| Corriendo | std ≥ 5.5 m/s² **o** ≥ **7 pasos en 3 s** (≈ 140 pasos/min) |
| Caminando | en otro caso |

Caminar rápido ronda 120–130 pasos/min y correr 150–180. La cadencia separa
ambos aunque la intensidad quede cerca del umbral.

Tiempos de aviso simulados (más ~0.3 s del motor de voz), todos ≤ 3 s:

| Transición | Aviso |
|---|---|
| quieto → caminar | 2.1 s |
| caminar → correr | 1.8 s |
| caminar → quieto | 1.8 s |
| girar o agitar el teléfono sin caminar | sin aviso ✔ |

### 3.3 Caídas (`fall_detector.dart`)

Una caída se confirma si se cumplen las tres condiciones:

1. **Impacto ≥ 1.8 g**, o **≥ 1.4 g si antes hubo caída libre** (|a| < 0.5 g
   durante ≥ 80 ms). La segunda vía cubre los teléfonos con el sensor
   recortado y las caídas sobre superficies blandas.
2. **Cambio de orientación ≥ 35°**: el vector de gravedad de antes (−1.5 a
   −0.3 s) frente al de después (+0.5 a +1.5 s). De pie → tumbado ≈ 90°.
3. **Reposo posterior**: desviación estándar ≤ 3.0 m/s².

Los golpes al correr fallan la condición 3 y los saltos fallan la 2. Además
hay una espera de 10 s entre detecciones.

**Nuevo:** cuando se descarta un impacto por la orientación, el *Registro de
eventos* lo explica, por ejemplo: *"Impacto 2.3 g descartado: giro 18°
(< 35°)"*. Así se ve qué umbral ajustar en ⚙ Calibración. Los descartes por
"siguió moviéndose" no se muestran, porque al correr son normales.

---

## 4. Historial de actividad física: CRUD con Supabase (BaaS)

### 4.1 Por qué Supabase

| | Supabase | Firebase (Firestore) |
|---|---|---|
| Modelo | PostgreSQL (tablas, SQL, `CHECK`) | Documentos NoSQL |
| Seguridad | Row Level Security en SQL | Reglas en su propio lenguaje |
| Validación en el servidor | `CHECK` en la tabla | Reglas |
| Consultas de historial (orden, filtros, totales) | SQL natural | Requiere índices compuestos |

Un historial de sesiones es tabular: fecha, duración, pasos, distancia. Encaja
naturalmente en una tabla SQL.

### 4.2 Base de datos (`supabase/schema.sql`)

Tabla `public.activity_sessions`:

| Columna | Tipo | Notas |
|---|---|---|
| `id` | uuid | PK, generado |
| `user_id` | uuid | `default auth.uid()`; lo pone la BD, no la app |
| `title` | text | ≤ 80 caracteres |
| `activity_type` | text | `walking` / `running` / `mixed` / `other` (CHECK) |
| `source` | text | `manual` / `steps` / `gps` / `monitor` |
| `started_at` | timestamptz | |
| `duration_seconds` | int | ≥ 0 |
| `steps` | int | ≥ 0 |
| `distance_meters` | double | ≥ 0 |
| `calories` | int | opcional |
| `falls_detected` | int | caídas detectadas en la sesión (reto) |
| `notes` | text | ≤ 500 caracteres |
| `created_at`, `updated_at` | timestamptz | `updated_at` lo actualiza un trigger |

**Seguridad:**
- **RLS activado**, con 4 políticas (select / insert / update / delete) con
  `auth.uid() = user_id`: cada deportista solo ve y modifica lo suyo.
- `GRANT` solo al rol `authenticated`; el rol `anon` no tiene acceso.
- **Inicio de sesión anónimo de Supabase**: la primera vez que se usa el
  historial se crea un usuario anónimo para ese teléfono. La sesión queda
  guardada, así que el historial se mantiene entre aperturas sin pedir un
  correo (la app ya protege la entrada con la huella).
- En la app va la **publishable key**, que es pública por diseño con RLS. La
  *secret key* nunca va en la app.

Prueba hecha contra el proyecto real:

| Prueba | Resultado |
|---|---|
| Sesión anónima | ✔ |
| Insert / select / update / delete | ✔ (`updated_at` cambia) |
| Otro usuario ve las filas | no, lista vacía ✔ |
| Sin token | 401 ✔ |
| `activity_type` inválido | rechazado por CHECK ✔ |

### 4.3 En la app

```
features/history/
├── domain/
│   ├── entities/activity_record.dart        # modelo + JSON
│   ├── repositories/activity_history_repository.dart   # contrato CRUD
│   └── services/calorie_estimator.dart      # kcal = MET × 70 kg × horas
├── data/repositories/supabase_activity_history_repository.dart
└── presentation/
    ├── cubit/history_cubit.dart             # estado + CRUD + resumen
    ├── pages/history_page.dart              # READ, filtros, resumen 7 días
    ├── pages/activity_form_page.dart        # CREATE / UPDATE / DELETE
    └── widgets/ (record_card, save_session_card, delete_record_dialog)
```

| Operación | Cómo se usa |
|---|---|
| **Create** | Al detener pasos, GPS o el detector aparece **"¡Sesión terminada! → Guardar"** con el formulario prellenado. También con **"Nuevo registro"** en Historial (manual). |
| **Read** | Historial: lista ordenada por fecha, filtro por tipo, resumen de 7 días y resumen de *hoy* en el inicio. Desliza hacia abajo para actualizar. |
| **Update** | Toca un registro → editar → *Guardar cambios*. |
| **Delete** | Icono 🗑 en la tarjeta o en el formulario, con confirmación. Es optimista: si falla la red, el registro vuelve a la lista. |

El formulario valida:
- duración: 1–1440 min, obligatoria;
- pasos: ≤ 200 000;
- distancia: ≤ 500 km;
- fecha: no puede ser futura.

Las calorías se pueden calcular con el botón *Calcular* (METs: caminar 3.5,
correr 9.8, mixta 6.0). Los errores de red se muestran en español ("Sin
conexión a internet…").

---

## 5. Claymorfismo

`lib/core/theme/clay_theme.dart` y `lib/core/widgets/clay.dart`.

Simula superficies de plastilina:
- colores pastel por módulo (lila, durazno, menta, cielo, mantequilla);
- bordes muy redondeados (28 px o más);
- **sombra exterior difusa** del color de la superficie;
- **brillo blanco** arriba a la izquierda;
- **degradado de fondo** de claro (arriba a la izquierda) a oscuro (abajo a
  la derecha), que da el efecto "inflado". Flutter no tiene sombras
  interiores, así que se simulan con este degradado, que va debajo del
  contenido para no restar contraste a los textos.

| Widget | Uso |
|---|---|
| `ClayContainer` | Tarjetas. `inset: true` para campos hundidos |
| `ClayButton` | Botón que se "aplasta" al presionarlo (escala + menos sombra) |
| `ClayIconButton`, `ClayIconBadge`, `ClayChoiceChip`, `ClayTextField`, `ClayStat` | Controles comunes |
| `ClayScaffold` | Fondo con burbujas decorativas y cabecera con botón atrás |

---

## 6. Reto (v1): resumen de decisiones

- **`sensors_plus` y no `activity_recognition_flutter`**:
  - el reto necesita datos crudos de todos modos para las caídas;
  - con datos crudos controlamos la latencia (límite de 3 s);
  - funciona sin Google Play Services ni internet.
- **`flutter_tts`**: motor de voz nativo de Android, sin conexión, con
  ~0.3 s de latencia. Se prueba la voz en español en el orden
  `es-US` → `es-MX` → `es-ES`. Cada aviso interrumpe al anterior
  (`stop()` + `awaitSpeakCompletion(false)`).
- **Debounce de estado estable (1 s)**: un estado se anuncia solo si se
  mantiene 1 s sin interrupción y es distinto del último anunciado.
- **Diálogo de caída**: no se puede cerrar sin responder; a los 15 s muestra un
  recuadro rojo, vibra y repite la pregunta por voz. Las caídas detectadas se
  guardan en el historial (`falls_detected`).
- **Calibración en la app (⚙)**: los umbrales se ajustan sin recompilar,
  porque la sensibilidad cambia entre teléfonos.

---

## 7. Permisos

| Permiso | Para qué | En ejecución |
|---|---|---|
| `INTERNET` | Supabase. **Flutter solo lo añade en debug**: sin esta línea el APK release no tendría red | No |
| `USE_BIOMETRIC` | Huella (Pigeon) | No |
| `ACTIVITY_RECOGNITION` | Pasos y detector | **Sí** (`permission_handler`) |
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | GPS | **Sí** (`geolocator`, juntos en Android 12+) |
| `VIBRATE` | Diálogo de caída | No |
| `HIGH_SAMPLING_RATE_SENSORS` | No limitar el muestreo en Android 12+ | No |
| `<queries>` `TTS_SERVICE` | Que `flutter_tts` encuentre el motor de voz (Android 11+) | — |

---

## 8. Tests

```bash
flutter test
```

| Archivo | Qué prueba |
|---|---|
| `test/step_detector_test.dart` | Conteo de pasos caminando, en la mano, corriendo y quieto; compara con el método v1 |
| `test/activity_monitor_test.dart` | Clasificador con y sin cadencia, debounce, latencia ≤ 3 s, caídas (impacto, caída libre, salto, correr) y motivo del descarte |
| `test/history_test.dart` | JSON de Supabase, calorías, CRUD completo del `HistoryCubit` (incluida la reversión del borrado si falla la red) |
| `test/widget_test.dart` | Login con huella: éxito y "sin huellas registradas" |

---

## 9. Estructura

```
lib/
├── main.dart                         # Supabase.initialize + DI + tema clay
├── core/
│   ├── config/supabase_config.dart
│   ├── di/injection_container.dart   # get_it
│   ├── platform/                     # device_api.g.dart (Pigeon) + screen_service
│   ├── sensors/                      # accel_sample, motion_sensor_datasource, step_detector
│   ├── theme/clay_theme.dart
│   ├── utils/formatters.dart
│   └── widgets/clay.dart
└── features/
    ├── auth/              # huella (Pigeon)
    ├── home/              # inicio con resumen de hoy
    ├── steps/             # contador de pasos (sensors_plus)
    ├── tracking/          # ruta GPS (geolocator)
    ├── activity_monitor/  # reto: voz + caídas
    └── history/           # CRUD Supabase
pigeons/device_api.dart    # definición Pigeon
supabase/schema.sql        # tabla, RLS, trigger
```
