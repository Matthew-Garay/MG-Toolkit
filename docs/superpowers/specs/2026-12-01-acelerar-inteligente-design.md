# Diseño: "Acelerar inteligente" con prueba de la mejora (v1.4)

## Para qué
Que después de pasar MG Toolkit los equipos queden **notablemente más rápidos**, no solo limpios.
A estas alturas el programa ya aplica casi todos los ajustes de Windows que sirven; lo que falta es
**encontrar el cuello de botella de cada equipo** y aplicar solo lo que a ese equipo le sirve,
y **demostrar la mejora** con números que el técnico pueda enseñar al cliente.

## Para quién
El técnico que atiende **PCs de oficina viejas** (disco mecánico, 4 GB de RAM, procesadores antiguos)
y **laptops de clientes**. Los equipos gamer no son el foco.

## Lo que pidió el usuario
1. Opción A: revisar el hardware, aplicar ajustes según el tipo de equipo y medir el antes y el después.
2. Después (proyecto aparte): opción C, buscador en el menú y panel en vivo del estado del equipo.

## Objetivos
- Una opción nueva **89 "Acelerar inteligente"** en la sección VELOCIDAD.
- **Detector de cuellos de botella** que dice en lenguaje claro qué frena al equipo.
- **Perfil automático** según el hardware: PC vieja, laptop o equipo moderno (el técnico puede cambiarlo).
- **Medición antes y después** con un panel en consola y una sección en la hoja de servicio (opción 84/T-ServiceSheet)
  y en el historial (87).
- Integración con **Dejar al 100% (100)**: el detector corre en el diagnóstico y sus arreglos de software entran
  como acciones de `Get-Fix100Actions`.

## No objetivos
- Ajustes "milagro" sin efecto comprobado (Nagle, LargeSystemCache, borrar Prefetch, "liberar ancho de banda QoS", etc.).
- Cambiar la BIOS (XMP, modo SATA) o instalar drivers de fabricantes: solo se avisa.
- Overclock o undervolt.
- Rediseño del menú (eso es la parte C).

## Anti-objetivos (sería un fracaso aunque funcione)
- Bajar la seguridad sin preguntar. Apagar la integridad de memoria (VBS/HVCI) **siempre pregunta**,
  y solo se ofrece en procesadores donde el costo es alto (ver abajo).
- Romper el uso de oficina: por ejemplo, desactivar la búsqueda de Windows en un equipo con Outlook
  (Outlook busca correos con ese servicio).
- Gastar la batería de la laptop: los ajustes de rendimiento son solo **enchufada** (valores AC).
- Prometer mejoras con números inventados. El panel solo muestra lo medido.
- Que no se pueda deshacer: todo cambio nuevo se guarda con `Save-BackupValue` / `Disable-ServiceTracked`
  y la opción 17 lo revierte.

## Restricciones
- Todo dentro de `MG Toolkit.bat` (PowerShell embebido), sin descargas. Compatible con Windows 7 SP1 y
  PowerShell 2.0: lo que no exista en 7/8 se avisa con `Show-NotSupported`, no falla.
- Respeta el modo simulación (`$global:DryRun`) y Ctrl+C (cancela solo la tarea).
- Texto del .bat en ASCII (sin tildes), como el resto del archivo.

## Enfoques considerados
- **A. Acelerar inteligente + prueba de la mejora (elegido).** Una opción que diagnostica, elige perfil
  y aplica solo lo útil; mide antes y después. Más trabajo, pero es lo que de verdad acelera y da algo que
  mostrar al cliente.
- **B. Cada revisión como opción suelta.** Más simple, pero el técnico tiene que saber qué elegir y el menú,
  ya de más de 100 opciones, se vuelve más pesado. Descartado.
- **C. Primero el diseño (buscador, panel en vivo).** Se ve mejor pero no acelera. Va después de A, como
  proyecto aparte.

## Cómo funciona

### 1. Detector de cuellos de botella (`Get-Bottlenecks`)
Devuelve una lista de hallazgos `{ Id, Tipo = Arreglable|Nota, Gravedad, Texto, Solucion }`.
Los **Arreglables** se pueden corregir con software; las **Notas** son de hardware/BIOS y no bajan la
puntuación (misma regla que la v1.2).

| Id | Revisión | Tipo | Cómo se detecta |
|---|---|---|---|
| `hdd` | Windows en disco mecánico | Nota | `Get-PhysicalDisk` MediaType / SpindleSpeed del disco del sistema (Win7: `Win32_DiskDrive` + prueba de lectura aleatoria) |
| `ramlow` | RAM insuficiente (≤ 4 GB, o > 85 % usada en reposo) | Nota | `Win32_ComputerSystem`, `Win32_OperatingSystem` |
| `ramxmp` | RAM más lenta que su velocidad nominal | Nota | `Win32_PhysicalMemory`: `ConfiguredClockSpeed` < `Speed` |
| `ramch` | Un solo módulo (sin doble canal) habiendo ranuras libres | Nota | número de módulos vs `Win32_PhysicalMemoryArray.MemoryDevices` |
| `ssdfull` | Disco del sistema con más de 90 % ocupado | Arreglable | reusa la limpieza dirigida de la opción 100 |
| `vbs` | Integridad de memoria (HVCI) activa en CPU sin soporte eficiente | Arreglable (pregunta) | `Win32_DeviceGuard` (`SecurityServicesRunning` contiene 2); CPU Intel anterior a 8.ª gen o AMD anterior a Zen 2 |
| `throttle` | Procesador frenado (calor o ahorro) | Nota / Arreglable | carga de 5 s y contador `Processor Information\% Processor Performance` (Win8+) o `CurrentClockSpeed` vs `MaxClockSpeed`; si es por plan de energía → Arreglable |
| `power` | Laptop en ahorro de energía / modo de energía "Mejor eficiencia" estando enchufada | Arreglable | plan activo y overlay de energía de Windows 10/11 |
| `tasks` | Tareas programadas de actualizadores de terceros | Arreglable | lista conocida (Google, Adobe, CCleaner, Opera, Java, fabricantes de PC) sobre `schtasks /query` |
| `startup` | Más de 8 programas activos al inicio | Nota | reusa `Get-StartupEntries` (desactivar sigue siendo decisión del usuario) |
| `gpu` | Pantalla con driver genérico (Microsoft Basic Display) | Nota | `Win32_VideoController` |
| `disk100` | Disco al 100 % de actividad en reposo | Nota | contador `PhysicalDisk(_Total)\% Idle Time` durante 10 s; nombra el proceso con más E/S |

### 2. Perfil automático (`Get-SpeedProfile`)
- **PC vieja**: disco del sistema HDD, o RAM ≤ 4 GB, o CPU de 4 hilos o menos y de más de 8 años.
- **Laptop**: tiene batería (`Win32_Battery`) y no es PC vieja.
- **Moderno**: lo demás.

Se muestra el perfil y el motivo ("PC vieja: Windows esta en disco mecanico y tiene 4 GB"). El técnico
puede pulsar ENTER para aceptarlo o elegir otro.

### 3. Qué aplica cada perfil
Todo con `Step` (respeta simulación) y registrado para la opción 17.

| Ajuste | PC vieja | Laptop | Moderno |
|---|---|---|---|
| Plan de energía (`M4-Power`, solo AC) | sí | sí (solo AC, la batería queda igual) | sí |
| Efectos visuales (`M4-Visual`) | sí | pregunta | no |
| Apps en segundo plano y telemetría (`M4-Telemetry`) | sí | sí | sí |
| SysMain | Manual si HDD y RAM ≤ 4 GB | sin cambios | sin cambios |
| Búsqueda de Windows (WSearch) | inicio retrasado si HDD; **no se toca si Outlook está instalado** | sin cambios | sin cambios |
| Tareas de actualizadores (`tasks`) | desactivar (pregunta, T = todas) | igual | igual |
| VBS/HVCI (`vbs`) | ofrece apagar, pregunta | ofrece apagar, pregunta | no (CPU moderna no lo necesita) |
| Programas de inicio | muestra la lista con lo que más pesa y abre `M4-Startup` | igual | igual |
| Archivo de paginación automático (`M2-Pagefile`) | sí | sí | sí |
| Optimizar disco (`M3-Defrag`) | sí | sí | sí |

Ajustes nuevos que se necesitan:
- `Disable-ThirdPartyUpdaterTasks`: desactiva las tareas de la lista conocida con `schtasks /Change /Disable`,
  guardando `TAREA|<nombre>` en el respaldo (la opción 17 ya sabe restaurarlo).
- `Set-MemoryIntegrity $false`: pone `HypervisorEnforcedCodeIntegrity\Enabled = 0` con respaldo; avisa que
  hace falta reiniciar y que baja la protección contra drivers maliciosos.
- `Set-WSearchDelayed`: `Automatic (Delayed Start)` con respaldo.

### 4. Medición antes y después (`Get-SpeedMetrics`)
| Métrica | Fuente |
|---|---|
| Tiempo de encendido | último evento 100 de `Microsoft-Windows-Diagnostics-Performance/Operational` (`BootTime`, en ms). Si no hay evento: "sin dato" |
| RAM ocupada en reposo (%) | `Win32_OperatingSystem` tras 30 s sin actividad del programa |
| Procesos abiertos | `Get-Process` |
| Programas al inicio activos | `Get-StartupEntries` |
| Índice de rendimiento (opcional) | `Invoke-Benchmark $false` (sin disco, rápido) |

Flujo:
1. Medir **antes** y guardar en `ProgramData\MGToolkit\acelerar.xml` junto con el perfil y los ajustes aplicados.
2. Aplicar el perfil.
3. Medir RAM, procesos e inicio **al momento**.
4. Preguntar "Reiniciar ahora para medir el encendido? (S/N)". Si dice S: tarea programada al iniciar sesión
   (mismo mecanismo que `Register-Fix100Resume`) que abre `MG Toolkit.bat --continuar-acelerar`, espera
   2 minutos a que Windows se asiente, mide y muestra el panel.
5. El panel **antes/después** usa el mismo estilo de `Write-ScoreBar` y del panel de la opción 100:
   ```
     ANTES        DESPUES      METRICA
     92 s    ->   41 s         Encendido de Windows
     78 %    ->   52 %         RAM ocupada en reposo
     187     ->   121          Procesos abiertos
     14      ->   6            Programas al inicio
   ```
   Verde si mejora, rojo si empeora, gris sin dato.
6. Guarda una instantánea en el historial (87) y agrega la sección "Velocidad: antes y después" a la hoja de
   servicio (T-ServiceSheet) y al informe HTML.
7. Lista aparte **"Para que sea aun mas rapido (hardware)"** con las Notas: SSD, más RAM, segundo módulo,
   activar XMP en la BIOS, limpieza/pasta térmica, driver de video del fabricante.

### 5. Integración con "Dejar al 100%"
- `Get-Diagnostics` agrega los hallazgos de `Get-Bottlenecks` (los Arreglables en la puntuación, las Notas en
  notas).
- `Get-Fix100Actions` mapea `power`, `tasks`, `ssdfull`. `vbs` **no** se aplica solo en la opción 100 porque
  siempre pregunta; queda como pendiente para el técnico.
- La métrica de antes/después se toma al inicio y al final de la opción 100 y se muestra en su panel final.

## Decisiones de Claude (corregibles)
- Número de opción **89** y nombre "Acelerar inteligente (detecta que lo frena)".
- WSearch no se desactiva nunca, solo se retrasa, y no se toca si hay Outlook.
- Umbral "muchos programas al inicio": 8.
- La lista de CPUs donde se ofrece apagar VBS: Intel hasta 7.ª generación, AMD anterior a Zen 2 (Ryzen 3000).
- Espera de 2 minutos tras el reinicio antes de medir; cancelable con C como en la opción 100.
- En modo simulación: diagnostica y mide, no aplica nada ni reinicia.

## Lo que queda para quien lo construya
- Lista exacta de tareas de actualizadores (nombres en `schtasks`).
- Heurística fina de "CPU de más de 8 años" (por familia/nombre).
- Cómo detectar el overlay de energía de Windows 10/11 sin APIs no documentadas; si no hay forma fiable,
  dejar solo el plan de energía.
- Textos finales de pantalla y del manual (MANUAL.md, README.md, novedades v1.4).
