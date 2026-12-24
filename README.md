# MG Toolkit

**Mantenimiento, reparación y optimización de Windows en un solo archivo** · Creado por **Matthew Garay**

MG Toolkit reúne en un solo `MG Toolkit.bat` lo que hace un técnico de soporte con una PC: limpiar, acelerar, reparar Windows, buscar virus y malware escondido, respaldar, actualizar y diagnosticar. Funciona en **Windows 7, 8, 8.1, 10 y 11**, con una ventana sencilla o desde la consola.

Solo usa herramientas que ya trae Windows (DISM, SFC, CHKDSK, Microsoft Defender, robocopy, pnputil, winget). No instala nada por su cuenta, y todo lo que cambia se puede deshacer.

![Interfaz gráfica de MG Toolkit](docs/captura-gui.png)

## Inicio rápido

1. Descarga el proyecto: botón verde **Code** → **Download ZIP**, y descomprímelo.
2. Haz doble clic en `MG Toolkit.bat` y acepta los permisos de administrador.
3. Se abre la ventana: muestra el estado del equipo y por dónde empezar. Elige una sección a la izquierda o escribe en el buscador lo que necesitas (*disco*, *virus*, *impresora*) o el número de una opción.

¿No sabes por dónde empezar? **Dejar al 100%** (opción 1): revisa el equipo, lo arregla y, si hace falta, reinicia y sigue solo.

¿Primera vez en un equipo? Usa **Probar sin cambiar nada**: muestra lo que haría cada herramienta, sin aplicarlo.

## Formas de usarlo

| Cómo | Comando | Para qué |
|---|---|---|
| Ventana | doble clic en `MG Toolkit.bat` | Estado del equipo, secciones con una explicación de cada herramienta, buscador y botones para ejecutar o probar sin cambiar nada |
| Menú de consola | `"MG Toolkit.bat" --consola`, o el botón *Menú de consola* de la ventana | Todas las opciones en 3 columnas, por número |
| Una sola opción | `"MG Toolkit.bat" --opcion 5` | Ejecuta esa opción y se cierra (útil en scripts) |
| Simulación | `"MG Toolkit.bat" --dry-run` | Muestra lo que haría, sin cambiar nada (se combina con `--opcion`) |

Mientras corre una tarea, **Ctrl+C la cancela** y vuelves al menú. Las opciones 1, 3 y 92 abren además una **ventana de progreso** con cada paso en vivo (en verde lo que salió bien, en ámbar los avisos y en rojo los errores), un botón Cancelar y, al terminar, *Abrir informe*.

## Qué opción usar

| Situación | Opciones |
|---|---|
| Dejar el equipo perfecto sin estar encima | **1** |
| PC lenta | **92** (detecta qué la frena y aplica solo lo útil) → **16** (programas de inicio) |
| Publicidad, páginas que se abren solas, navegador secuestrado | **93** (malware escondido) → **40** (antivirus) |
| Disco lleno | **11** (qué ocupa) → **5** (temporales y limpieza profunda de Windows) |
| Windows falla o da errores | **64** (DISM + SFC) → **68** (Windows Update) |
| Sin internet o internet lento | **30** (diagnóstico) → **67** (reparar red) → **31** (DNS) |
| Impresora trabada | **69** |
| Se apaga solo o pantallas azules | **58** (historial de fallos) → **72** (probar RAM) |
| Antes de formatear | **42** (archivos) → **43** (drivers) → **55** (claves WiFi) |
| Después de formatear | **24** (actualizaciones) → **27** (drivers) → **26** (programas básicos) |
| Ver el estado sin cambiar nada | **4** (informe con puntuación de 0 a 100) |
| Algo dejó de funcionar tras un cambio | **21** (deshacer) |

Todas las opciones, con su explicación, están en el **[manual](MANUAL.md)**.

## Lo más destacado

- **Dejar al 100% (1):** diagnostica, hace el mantenimiento completo, arregla cada pendiente y, si hace falta, **reinicia solo y continúa al iniciar sesión** (hasta 5 rondas). Termina con un panel de antes y después.
- **Acelerar inteligente (92):** detecta qué frena al equipo (disco mecánico, RAM lenta o en un solo canal, disco lleno, procesador frenado por temperatura, disco al 100 %, dos antivirus activos, telemetría del fabricante). Aplica solo lo útil según el hardware (PC vieja, laptop o moderna) y mide el antes y el después, incluido el tiempo de encendido.
- **Buscar malware escondido (93):** revisa programas de inicio, tareas programadas, servicios, exclusiones del antivirus, escondites avanzados (WMI, Winlogon, programas secuestrados), DNS, programas de control remoto, cuentas de administrador ocultas, accesos directos y, en Chrome, Edge y Brave, extensiones, notificaciones basura, buscador y página de inicio cambiados, y las políticas con las que el adware secuestra el navegador. Muestra solo lo sospechoso, con el motivo.
- **Informe con puntuación (1 a 4):** una puntuación de 0 a 100 que solo cuenta lo que se puede arreglar con software, la lista de pendientes con su solución y, aparte, las notas de hardware e historial.
- **Para técnicos:** ficha técnica del equipo (50), historial de análisis (62), migración a otro equipo (83), hoja de servicio para el cliente (84) y mantenimiento semanal programado (85).

## Qué incluye

| Área | Herramientas |
|---|---|
| **Hacer todo** | Dejar al 100% · Todo preguntando paso a paso · Todo automático · Solo diagnóstico con informe |
| **Limpieza** | Temporales y basura · Liberador de espacio de Windows · Caché de navegadores · Papelera · Hibernación · Archivos grandes · Qué ocupa el disco · Duplicados · Apps basura de fábrica · Caché de Teams y Outlook |
| **Velocidad** | Acelerar inteligente · Máximo rendimiento · Liberar RAM · Programas de inicio · Qué consume más · Servicios sin uso · Telemetría, anuncios, Bing, Copilot y widgets · Pruebas de rendimiento · Velocidad del disco · Inicio rápido · Deshacer cambios |
| **Actualizar** | Windows Update · Drivers · Todos los programas (winget) · Programas básicos · Compatibilidad con Windows 11 · Desinstalar programas |
| **Red e internet** | Probar internet · Cambiar DNS · Programas conectados · Archivo hosts · Quitar proxy de publicidad · Sincronizar la hora · Escanear la red · IP, MAC e IP pública · Pasar WiFi a otro equipo · Unidades de red y carpetas compartidas |
| **Seguridad y respaldo** | Antivirus (rápido, completo y sin conexión) · Malware escondido · Seguridad avanzada (puertos, SMBv1, cuentas) · Punto de restauración · Respaldo de archivos y drivers · Cuentas de usuario · BitLocker · Escritorio remoto · Contraseñas guardadas · Historial de memorias USB |
| **Reparación** | DISM + SFC · CHKDSK · Optimizar disco · Red · Windows Update · Impresora · Servicios trabados · Firewall · Probar RAM · Dispositivos con problemas · Búsqueda · Iconos · Suspensión · Arranque · Tienda · Office · Audio · Dispositivos fantasma · Perfil temporal |
| **Información** | Ficha técnica · Salud del disco (SMART) · Temperaturas · Batería · Activación de Windows y Office · WiFi · Clave de producto · Programas instalados · Historial de fallos · BIOS y soporte del fabricante · Encendidos y apagados · Historial de análisis · Informes de energía |
| **Sistema** | Mantenimiento semanal · Modo simulación · Modo seguro y BIOS · Atajos a herramientas de Windows |

## Seguridad

- Crea un **punto de restauración** antes de los cambios grandes.
- Guarda el valor original de cada ajuste de velocidad y privacidad: la opción **21** lo deshace.
- Las acciones delicadas (red, firewall, reinicios, borrar `Windows.old`, desinstalar) **siempre preguntan**, aunque elijas "sí a todo".
- Solo borra temporales con **más de 1 día**, para no romper programas abiertos.
- El respaldo de archivos **solo copia**: nunca borra ni mueve.
- Las contraseñas WiFi y las claves **no se guardan** en el registro de actividad.
- **Buscar malware** no borra nada: lo que elijas se desactiva y se puede volver a activar.
- Nunca desactiva los actualizadores de navegadores, Adobe, Java o Zoom, que traen parches de seguridad.
- La tarea que continúa después de reiniciar ejecuta una copia protegida en `ProgramData`, que solo los administradores pueden cambiar.

## Requisitos

- Windows 7 SP1, 8, 8.1, 10 u 11 (32 o 64 bits).
- Cuenta de administrador.
- Internet solo para actualizaciones, instalar programas y actualizar el antivirus.

En Windows 7 y 8 el programa se adapta solo: lo que esas versiones no tienen se avisa en pantalla en vez de fallar ([detalle en el manual](MANUAL.md#6-windows-7-y-8)). Funciona con PowerShell 2.0, el que trae Windows 7.

Los informes y registros se guardan en `Escritorio\MG Toolkit - Informes` (opción **87**).

## Novedades de la v2.4

- **Malware e intrusos (93):** exclusiones de Defender, escondites avanzados, DNS cambiado, programas de control remoto (ideal para víctimas de estafas de "soporte técnico") y cuentas de administrador ocultas. **C** desactiva todo lo rojo de una vez.

**v2.3**

- **Navegador secuestrado (93):** detecta sitios con notificaciones basura, buscador o página de inicio cambiados y accesos directos del navegador con una página pegada. Repara los accesos directos y abre la página de ajustes exacta para lo demás.

**v2.2**

- **Quitar el antivirus que sobra (92):** con dos antivirus activos se ofrece desinstalar el que no es de Microsoft.
- **Limpieza más profunda (5, 1 y 3):** el Liberador de espacio de Windows en automático.
- **Diagnóstico más rápido:** Windows Update busca en segundo plano mientras se revisa lo demás.

El historial completo de versiones está en el **[CHANGELOG](CHANGELOG.md)**. Desde la v2.0 las opciones están numeradas del 1 al 93; si usabas `--opcion N` con números anteriores, revísalos ahí.

## Desarrollo

Las pruebas cargan las funciones del `.bat` sin ejecutar el programa:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1
```

Cada cambio en GitHub se revisa automáticamente: que el código no tenga errores de sintaxis y que todas las opciones del menú estén en el manual. El `.bat` debe mantenerse en ASCII y con saltos de línea CRLF.

## Licencia

Licencia **MIT**: puedes usarlo, copiarlo, modificarlo y compartirlo, incluso con fines comerciales, siempre que mantengas el aviso de copyright. Se entrega "tal cual", sin garantía. Ver [LICENSE](LICENSE).

## Autor

Creado por **Matthew Garay**.
