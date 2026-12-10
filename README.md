# Fitness Tracker — Taller 13: Platform Channels + Reto

Aplicación Flutter para Android que usa **Platform Channels** para acceder a
funciones nativas (biometría, acelerómetro y GPS) y, como reto, un **detector
de actividad física con aviso por voz y detección de caídas** hecho con
plugins (`sensors_plus` + `flutter_tts`).

---

## 1. Puesta en marcha

El repositorio contiene solo los archivos propios del taller. Los archivos que
genera Flutter (Gradle wrapper, `settings.gradle.kts`, iconos, estilos…) se
crean con `flutter create`, que **no sobrescribe** los archivos existentes.

En Windows basta con ejecutar `configurar_proyecto.bat` (doble clic), o a mano:

```bash
cd fitness_tracker
flutter create --org com.tuinstituto --project-name fitness_tracker --platforms android .
flutter pub get
flutter analyze
flutter test
flutter run            # con el celular conectado por USB
```

APK para la demostración en campo traviesa:

```bash
flutter build apk --release
# build/app/outputs/flutter-apk/app-release.apk
```

---

## 2. Parte básica (Platform Channels)

| Módulo | Canal | Tipo | Archivos |
|---|---|---|---|
| Biometría | `com.tuinstituto.fitness/biometric` | MethodChannel | `features/auth/...`, `MainActivity.kt` |
| Pasos | `com.tuinstituto.fitness/accelerometer` (+ `/control`) | EventChannel + MethodChannel | `accelerometer_datasource.dart`, `step_counter_widget.dart` |
| GPS | `com.tuinstituto.fitness/gps` (+ `/stream`) | MethodChannel + EventChannel | `features/tracking/...` |

Flujo: `LoginPage` (huella) → `HomePage` con la tarjeta del reto, el contador
de pasos y la ruta GPS dibujada con `CustomPaint`.

---

## 3. Reto: detector de actividad con aviso por voz

Pantalla: **Home → "Detector de actividad (Reto)" → Iniciar detector**.

```
sensors_plus (50 Hz) ─┬─► ActivityClassifier ─► StableStateDebouncer ─► flutter_tts
                      │     (ventana 1.5 s)       (1 s estable + distinto)   "Estás corriendo"
                      └─► FallDetector ─► Diálogo "¿Estás bien?" (15 s → recordatorio) + voz
```

| Requisito | Dónde se cumple |
|---|---|
| Detectar caminar / correr / detenerse de forma continua | `ActivityClassifier` evaluado cada 200 ms |
| Anunciar cada cambio en voz alta, en español, en ≤ 3 s | `ActivityMonitorCubit` + `VoiceDataSourceImpl` (peor caso medido 2.4 s + ~0.3 s TTS) |
| Detectar caída y mostrar diálogo inmediato | `FallDetector` (confirma 1.4 s tras el impacto) + `FallAlertDialog` |
| Mensaje secundario a los 15 s sin respuesta | `FallAlertDialog` (recuadro rojo + vibración + aviso por voz) |
| Evitar avisos repetitivos o falsos (debounce) | `StableStateDebouncer` |
| Permisos declarados y pedidos en ejecución | `AndroidManifest.xml` + `MotionSensorDataSourceImpl.requestPermissions()` |

### 3.1 Detección de actividad: `sensors_plus` vs `activity_recognition_flutter`

| Criterio | `sensors_plus` | `activity_recognition_flutter` |
|---|---|---|
| Qué devuelve | Datos crudos x, y, z (m/s²) a la frecuencia pedida | Eventos ya clasificados (`WALKING`, `RUNNING`, `STILL`, `ON_FOOT`…) con confianza 0–100 |
| Qué hay que procesar | Magnitud, ventana, umbrales y clasificación (lo hacemos nosotros) | Casi nada: filtrar por confianza |
| Latencia | La controlamos (ventana 1.5 s + debounce 1 s) | La decide la API de Google Play Services; entrega eventos cuando el sistema detecta una transición y puede tardar bastante más de 3 s |
| Soporte | Plugin oficial de *Flutter Community (plus)*, muy usado y con publicaciones frecuentes | Mantenido por carp.dk, comunidad mucho más pequeña; necesita servicio en primer plano y Google Play Services |
| Caídas | Sirve (datos crudos) | No sirve |

**Elección: `sensors_plus`.** Motivos:

1. **El reto exige `sensors_plus` de todas formas** para detectar caídas. Usarlo
   también para la actividad deja un único stream del sensor, una sola
   dependencia y un solo permiso, en lugar de dos pipelines distintos.
2. **El límite de 3 s.** Con datos crudos controlamos la latencia de punta a
   punta. Con `activity_recognition_flutter` el sistema decide cuándo entregar
   la transición y no podemos garantizar el tiempo exigido en la demostración.
3. **Alcance de la app.** Solo hay que distinguir 3 estados (quieto, caminar,
   correr) con el teléfono encima; no se necesita detectar bicicleta o
   vehículo, que es donde el clasificador de Google aporta más.
4. **Funciona sin Google Play Services ni internet**, útil en campo traviesa.

El coste es procesar los datos nosotros: lo resolvemos con una métrica simple
y explicable.

**Algoritmo (`activity_classifier.dart`):**

- Magnitud resultante: `|a| = √(x² + y² + z²)`. No depende de cómo esté
  orientado el teléfono en el bolsillo; en reposo vale ≈ 9.81 m/s² (1 g).
- Ventana deslizante de **1.5 s** (~75 muestras a 50 Hz): contiene ~3 pasos
  caminando y ~4–5 corriendo, así que la medida es estable, y es lo bastante
  corta para reaccionar rápido.
- Desviación estándar de `|a|` en la ventana = intensidad del movimiento:

| Estado | Desviación estándar | Valores típicos de referencia* |
|---|---|---|
| Quieto | `< 1.0 m/s²` | 0.05–0.5 (ruido del sensor y pulso de la mano) |
| Caminando | `1.0 – 5.5 m/s²` | 1.5–4.5 |
| Corriendo | `≥ 5.5 m/s²` | 6–12 |

  \* Orientativos: dependen del teléfono y de dónde se lleve; por eso se
  ajustan con el panel de calibración (sección 3.5).
- Muestreo `SensorInterval.gameInterval` (20 ms ≈ 50 Hz): un paso dura ~500 ms
  y un impacto de caída 20–100 ms; 50 Hz captura ambos sin el gasto de batería
  del modo "fastest".

### 3.2 Detección de caída (`fall_detector.dart`)

Ningún paquete de actividad detecta caídas, así que se trabaja con los datos
crudos de `sensors_plus` (`accelerometerEventStream`, **con** gravedad, porque
necesitamos el vector de gravedad para medir la orientación).

Se confirma una caída solo si se cumplen **tres condiciones**:

| # | Condición | Umbral | Justificación |
|---|---|---|---|
| 1 | **Impacto**: pico de la magnitud | `≥ 2.5 g` (24.5 m/s²) | Caminar rara vez supera 1.5–2 g, mientras que una caída contra el suelo produce picos de 3 g o más. En la literatura de detectores por umbral, Bourke et al. (2007) obtienen ~2.7 g para un sensor en el muslo (equivalente al bolsillo del pantalón) y ~3.5 g en el tronco; se usa 2.5 g, algo por debajo, para no perder caídas simuladas "suaves" en la demo. Correr puede acercarse a ese valor, por eso el impacto solo no basta y se exigen las condiciones 2 y 3. |
| 2 | **Cambio de postura**: ángulo entre el vector de gravedad medio antes (‑1.5 s a ‑0.3 s) y después (+0.4 s a +1.4 s) del impacto | `≥ 45°` | De pie el teléfono en el bolsillo está vertical; en el suelo queda casi horizontal (~90°). 45° está a mitad de camino y tolera que el teléfono gire algo en el bolsillo. |
| 3 | **Reposo posterior**: desviación estándar de la magnitud entre +0.4 s y +1.4 s | `≤ 2.5 m/s²` | Tras una caída la persona queda en el suelo. Se ignoran los primeros 400 ms para no contar los rebotes del golpe. |

**Mecanismos contra falsos positivos:**

- *Pico de ruido aislado o golpe al correr*: cumple (1) pero el usuario sigue
  moviéndose → falla (3), y la orientación no cambia → falla (2).
- *Salto*: impacto + reposo, pero se aterriza de pie → falla (2).
- *Varios picos del mismo golpe*: durante los primeros 400 ms se toma el pico
  mayor como impacto (un solo evento por golpe).
- *Cooldown de 10 s* tras una detección y no se evalúan caídas mientras el
  diálogo está abierto, para no abrir varios diálogos por la misma caída.

La confirmación llega **1.4 s después del impacto**, que para el usuario es
inmediato, y el diálogo aparece en ese momento.

**Diálogo (`fall_alert_dialog.dart`)**: no se puede cerrar tocando fuera ni con
"atrás"; muestra una cuenta regresiva de 15 s. Si no hay respuesta aparece un
**recuadro rojo secundario** pidiendo confirmación, el teléfono vibra y la voz
repite: *"No hemos recibido respuesta. Por favor, confirma si estás bien."*

### 3.3 Síntesis de voz: `flutter_tts`

Se usa `flutter_tts` porque usa el **motor TTS nativo de Android**: funciona
sin conexión, sin claves ni costo, con latencia baja (~0.2–0.4 s) y permite
elegir idioma. Las alternativas en la nube (Google Cloud TTS, ElevenLabs…)
necesitan internet y añaden segundos de red, lo que rompe el límite de 3 s en
campo abierto.

- Idioma: se prueban en orden `es-US`, `es-MX`, `es-ES`, `es` con
  `isLanguageAvailable`; si el teléfono no tiene voz en español la app muestra
  un aviso para instalarla.
- `awaitSpeakCompletion(false)` y `stop()` antes de cada `speak()`: el aviso
  más reciente interrumpe al anterior y nunca queda en cola, así no se acumula
  retraso.
- Volumen 1.0 (se usa al aire libre).
- Frases: "Estás caminando", "Estás corriendo", "Te has detenido",
  "Se detectó una posible caída. ¿Estás bien?".

### 3.4 Control del ruido: debounce (`stable_state_debouncer.dart`)

En streams, un *debounce* clásico emite un valor solo cuando el stream deja de
emitir durante un tiempo (útil, por ejemplo, en un buscador mientras se
escribe). El sensor **nunca deja de emitir**, así que aplicamos la misma idea
al **valor**: un estado se anuncia solo si

1. se ha mantenido **sin interrupciones durante 1000 ms**, y
2. es **distinto del último estado anunciado**.

Si aparece otro estado en medio, el cronómetro vuelve a cero.

**¿Por qué 1000 ms?**

- 1 s equivale a ~2 pasos caminando y ~3 corriendo: un tropiezo o un
  acelerón de medio segundo no llega a anunciarse (verificado en las pruebas
  con un pico de 600 ms de "corriendo" mientras se camina).
- La ventana de 1.5 s ya suaviza la señal; el debounce solo tiene que filtrar
  los cambios de clasificación que quedan cerca de los umbrales.
- **Presupuesto de latencia (requisito ≤ 3 s):** el cambio aparece en la
  ventana en ~0.6–1.4 s, el debounce añade 1.0 s y el TTS ~0.3 s. Peores casos
  medidos con señales sintéticas (`test/activity_monitor_test.dart` y
  simulación):

| Transición | Tiempo hasta el aviso |
|---|---|
| quieto → caminar | 1.2 s |
| caminar → correr | 1.8 s |
| correr → caminar | 2.0 s |
| caminar → quieto | 2.4 s |

  Con un debounce de 1.5 s el peor caso subiría a ~2.9 s + TTS y pasaría del
  límite; con menos de 0.7 s empiezan a colarse cambios falsos. Por eso el
  control deslizante de la app permite solo 500–1400 ms.

### 3.5 Calibración por dispositivo

La sensibilidad del acelerómetro varía entre teléfonos. En el detector, el
botón **⚙ (Calibración)** muestra la desviación estándar en vivo y permite
ajustar sin recompilar: umbral de quieto, umbral de correr, debounce, impacto
(g) y ángulo de orientación. Procedimiento sugerido antes de la demo:

1. Teléfono en el bolsillo, quieto 10 s → anotar la desviación (debe quedar
   por debajo del umbral "quieto").
2. Caminar 20 s y correr 20 s → el umbral de correr debe quedar entre ambos
   valores.
3. "Probar diálogo" para comprobar el diálogo y la voz de caída.

---

## 4. Permisos

| Permiso | Tipo | ¿Para qué? | ¿Se pide en ejecución? |
|---|---|---|---|
| `ACTIVITY_RECOGNITION` | Peligroso (Android 10+) | Datos de actividad física del usuario (contador de pasos y detector del reto) | **Sí**, `Permission.activityRecognition.request()` antes de iniciar el sensor |
| `BODY_SENSORS` | Peligroso | Declarado en el taller. El acelerómetro no lo necesita y Android 16 lo sustituye por permisos de salud, por eso se solicita pero no se exige | Se solicita |
| `HIGH_SAMPLING_RATE_SENSORS` | Normal (Android 12+) | Sin él los sensores quedan limitados a 200 Hz. Usamos 50 Hz, se declara para no depender del fabricante | No (se concede al instalar) |
| `VIBRATE` | Normal | Vibración del diálogo de caída | No |
| `<queries>` `TTS_SERVICE` | Visibilidad de paquetes (Android 11+) | Sin esta declaración `flutter_tts` no encuentra el motor de voz y la app queda muda sin dar error | No aplica |
| `USE_BIOMETRIC`, `ACCESS_FINE/COARSE_LOCATION` | — | Parte básica (huella y GPS) | Ubicación sí |

Además, mientras el detector está activo la pantalla se mantiene encendida
(`FLAG_KEEP_SCREEN_ON` vía el canal `com.tuinstituto.fitness/screen`): si se
apaga, Android pausa la app y los avisos se pierden durante la carrera.

---

## 5. Estructura

```
lib/
├── core/
│   ├── di/injection_container.dart          # get_it
│   └── platform/
│       ├── platform_channels.dart
│       └── screen_service.dart              # reto: pantalla encendida
├── features/
│   ├── auth/ ...                            # Módulo 1 (+ entidades/datasource de pasos)
│   ├── steps/presentation/widgets/step_counter_widget.dart
│   ├── tracking/ ...                        # Módulo 3 (GPS)
│   └── activity_monitor/                    # RETO
│       ├── data/datasources/
│       │   ├── motion_sensor_datasource.dart   # sensors_plus + permisos
│       │   └── voice_datasource.dart           # flutter_tts
│       ├── domain/
│       │   ├── entities/ (detection_config, motion_activity)
│       │   └── services/ (activity_classifier, fall_detector, stable_state_debouncer)
│       └── presentation/
│           ├── cubit/ (activity_monitor_cubit, activity_monitor_state)
│           ├── pages/activity_monitor_page.dart
│           └── widgets/ (fall_alert_dialog, calibration_sheet)
└── main.dart
test/
├── activity_monitor_test.dart   # clasificador, debounce, latencia ≤ 3 s, caídas
└── widget_test.dart             # login
```

## 6. Referencias

- sensors_plus: https://pub.dev/packages/sensors_plus
- activity_recognition_flutter: https://pub.dev/packages/activity_recognition_flutter
- flutter_tts: https://pub.dev/packages/flutter_tts
- Bourke, A. K., O'Brien, J. V., & Lyons, G. M. (2007). *Evaluation of a
  threshold-based tri-axial accelerometer fall detection algorithm*. Gait &
  Posture, 26(2), 194–199.
