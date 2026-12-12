# Manual de MG Toolkit

**Herramientas de Limpieza y Optimización de Windows** · v1.4.0 · Creado por **Matthew Garay**

Funciona en **Windows 7, 8, 8.1, 10 y 11**.

---

## 1. Cómo usarlo

1. Haz doble clic en `MG Toolkit.bat` y pulsa **Sí** cuando Windows pida permiso.
2. Escribe el **número** de una opción y pulsa `ENTER`.
3. Al terminar, pulsa `ENTER` y vuelves al **menú principal**, también desde los submenús (opciones avanzadas y atajos). Para salir escribe `0`.
4. Para **cancelar** una tarea larga (CHKDSK, antivirus, DISM…), pulsa `Ctrl+C`: se detiene lo que se estaba ejecutando, los pasos que faltan se saltan y vuelves al menú. El programa no se cierra.

Si algo falla de forma inesperada, el programa muestra el error y vuelve al menú principal en vez de cerrarse. El detalle queda en el log (opción **40**).

Cuando el programa pregunta, responde:

| Escribe | Significa |
|---|---|
| `S` / `N` | Sí / No |
| `T` | Sí a **todo** lo que queda, sin volver a preguntar |
| `1,3,5` | Varios números de una lista |

> **Primera vez en un equipo:** activa el **modo simulación (39)**. Muestra lo que haría sin cambiar nada.

## 2. Qué opción usar

| Situación | Opciones |
|---|---|
| Dejar el equipo perfecto sin estar encima | **100** (arregla, reinicia y sigue solo hasta llegar a 100) |
| PC lenta | **3** para ver la causa, luego **1** (preguntando) o **2** (automático) |
| Mantenimiento de un cliente | **2**: lo hace todo solo (30 a 90 min) y entrega un informe |
| Antes de formatear | **23** archivos → **24** drivers → **37** claves WiFi → **50** clave de Windows → **51** lista de programas |
| Después de formatear | **24** drivers → **18** actualizaciones → **49** drivers faltantes → **20** programas → **9** apps basura |
| Virus | **21** (si alguno "no se pudo eliminar", usa el análisis sin conexión) |
| Publicidad o páginas que llevan a otro sitio | **21** → **45** → **46** → **47** |
| Internet lento | **43** para ver la causa → **44** si el DNS es lento |
| "Conexión no segura" en todas las páginas | **48** (hora incorrecta) |
| Sin internet | **43** → **28** y reinicia |
| Virus que no se deja borrar | **52** → modo seguro → **21** |
| ¿Puede pasar a Windows 11? | **54** |
| Se apaga solo o pantallas azules | **55** para ver la causa → **56** → **33** |
| Algo no funciona (sonido, WiFi, USB) | **56** (dispositivos sin driver) |
| No encuentra archivos o el menú Inicio no busca | **59** |
| Iconos en blanco | **60** |
| No se suspende o se enciende solo | **61** |
| Fallos raros que no se van al apagar | **62** (desactivar inicio rápido) y reiniciar |
| Impresora trabada | **30** |
| Windows Update falla | **29** → reiniciar → **18** |
| Disco lleno | **57** para ver qué ocupa → **4** → **58** → **7** |
| Pantallas azules | **3** → **25** → **26** → **33** |
| Cambio de equipo del cliente | En el viejo **83 → 1**; en el nuevo **83 → 2** |
| Entregar el equipo al cliente | **84** (hoja de servicio para imprimir o guardar en PDF) |
| Se apaga o reinicia solo | **82** para ver cuándo y por qué → **55** → **35** |
| Sin sonido | **76** |
| Escritorio vacío / "perfil temporal" | **78** (desde otra cuenta de administrador) |
| Outlook o Teams fallan | **80** → **75** |
| La Tienda o la Calculadora no abren | **74** |
| Antes de cambiar BIOS, disco o placa | **65** (guardar la clave de BitLocker) |
| Pide contraseña una y otra vez (red, Outlook) | **67** |
| Puerto COM ocupado o USB que no se reconoce | **77** |
| Quién está conectado a la red | **69** |
| Conectar `Z:` a una carpeta del servidor | **72** |
| Datos completos del equipo (marca, modelo, piezas, serie) | **34** |
| Quitar telemetría, anuncios, Bing, Copilot y widgets | **15** (se deshace con **17**) |
| Revisar puertos abiertos, SMBv1, Escritorio remoto y cuentas | **85** |
| Saber si un equipo es rápido o lento comparado con otros | **86** |
| Ver qué mejoró desde la visita anterior | **87** |
| La batería dura poco o gasta en suspensión | **88** |

## 3. Las opciones

**Hacer todo (terminan con un informe)**
- **100** **Dejar al 100%**: revisa, hace el mantenimiento completo, arregla cada pendiente, **reinicia solo y continúa al iniciar sesión** hasta que no quede nada que el software pueda arreglar (máximo 5 rondas). Después de cada reinicio hay 15 segundos para cancelar con la tecla `C`. Si se interrumpe, la opción 100 lo retoma donde se quedó. Incluye limpieza de navegadores y papelera, cierre de procesos innecesarios, los ajustes de velocidad de la opción 89 que no necesitan preguntar y el reinicio de servicios trabados
- **89** **Acelerar inteligente**: revisa qué frena al equipo, propone un perfil (PC vieja, laptop o moderna) que puedes cambiar, aplica solo lo útil para ese perfil y muestra el antes y el después. Lo de hardware (SSD, RAM, pasta térmica, XMP en la BIOS) queda como recomendación. Puede reiniciar y medir el encendido solo. Todo se deshace con la opción **17**
- Las opciones **100**, **2** y **89** abren una **ventana de progreso** con cada paso en vivo; el botón **Cancelar** equivale a Ctrl+C. Las preguntas se siguen respondiendo en la consola
- **1** Todo preguntando paso a paso · **2** Todo automático · **3** Solo revisar (no cambia nada)
- Todos muestran una barra de progreso ("Paso 3 de 12") y terminan con un panel de **antes y después** en colores

**Limpieza**
- **4** Temporales y basura (solo archivos de más de 1 día)
- **5** Caché de navegadores (no borra contraseñas ni favoritos)
- **6** Vaciar la papelera
- **7** Hibernación (libera varios GB)
- **8** Buscar archivos grandes (solo muestra, no borra)
- **9** Quitar apps basura de fábrica (se pueden reinstalar desde la Tienda)
- **57** Ver qué ocupa el disco: carpetas ordenadas por tamaño. Escribe un número para entrar en una carpeta, o `A 3` para abrirla
- **58** Buscar archivos duplicados (solo muestra la lista, no borra nada)

**Velocidad**
- **10** Máximo rendimiento
- **11** Liberar RAM
- **12** Programas de inicio (`D 3` desactiva el 3, `A 3` lo reactiva)
- **13** Qué programas consumen más
- **14** Servicios sin uso (`3 M` manual, `3 D` deshabilitar, `3 A` volver a automático)
- **15** Quitar telemetría, anuncios y molestias. Muestra qué está activo y eliges qué quitar:
  telemetría y recolección de datos · anuncios, sugerencias y apps que se instalan solas · búsqueda de Bing en el menú Inicio · Copilot y Recall · widgets, noticias y chat · grabación de juegos en segundo plano · Edge en segundo plano y sus sugerencias · aviso de Teclas especiales y extensiones de archivo ocultas.
  Guarda el valor original de cada ajuste y **17** lo deja exactamente como estaba. No toca el antivirus, Windows Update, la Tienda ni el informe de errores
- **16** Medir velocidad del disco (LENTO = disco mecánico)
- **17** **Deshacer** los cambios de velocidad y de privacidad
- **86** Pruebas de rendimiento: procesador (un núcleo y todos), memoria RAM (velocidad y tiempo de respuesta) y disco. Da un **índice MG** comparable entre equipos (1000 = laptop de gama media de 2023 con Ryzen 5 y DDR5) y una tabla con todos los equipos medidos
- **62** Inicio rápido de Windows: activarlo o desactivarlo (desactivado, "Apagar" apaga del todo)

**Actualizar e instalar**
- **18** Actualizaciones de Windows
- **19** Actualizar programas
- **20** Instalar programas básicos (Chrome, 7-Zip, VLC, AnyDesk…)
- **49** Actualizar drivers desde Windows Update (eliges cuáles; crea un punto de restauración antes)
- **54** Compatibilidad con Windows 11: revisa procesador, RAM, disco, UEFI, arranque seguro y TPM, y dice qué se puede arreglar en la BIOS

**Red e internet**
- **43** Probar internet: router, pérdida de paquetes, DNS y velocidad de descarga, con el diagnóstico
- **44** Cambiar DNS a Cloudflare o Google, o volver a automático (no toca equipos con IP fija)
- **45** Programas conectados a internet (marca en amarillo los que están en carpetas sospechosas)
- **46** Revisar el archivo hosts y restaurarlo si un virus lo cambió (guarda una copia)
- **47** Quitar el proxy que pone la publicidad (adware)
- **48** Sincronizar la hora

**Seguridad y respaldo**
- **21** Buscar virus (rápido, completo o sin conexión)
- **22** Punto de restauración
- **23** Respaldar archivos a una USB (solo copia, nunca borra)
- **24** Respaldar o restaurar drivers
- **64** Cuentas de usuario: quién es administrador, cuentas activas y último inicio. Ofrece desactivar la cuenta de invitado
- **85** Seguridad avanzada: cifrado BitLocker, SMBv1 (el protocolo de WannaCry), Escritorio remoto sin autenticación a nivel de red, administradores, cuenta Administrador integrada, cuentas sin contraseña obligatoria y puertos abiertos con el programa que los abre. Ofrece corregir lo que se puede

**Reparación**
- **25** Reparar archivos de Windows (DISM + SFC)
- **26** Revisar errores del disco (CHKDSK)
- **27** Optimizar el disco
- **28** Reparar internet (corta la conexión unos segundos; no borra una IP fija)
- **29** Reparar Windows Update
- **30** Destrabar la impresora
- **31** Reiniciar servicios trabados (audio, impresión, red)
- **32** Restablecer el firewall (borra las reglas de los programas)
- **33** Probar la memoria RAM (reinicia el equipo)
- **56** Dispositivos con problemas: los que no tienen driver o fallan, con su ID para buscar el driver
- **59** Reparar la búsqueda de Windows (reconstruye el índice; tarda unas horas en segundo plano)
- **60** Reparar iconos en blanco o equivocados (el escritorio parpadea unos segundos)
- **61** Problemas de suspensión: qué impide que se suspenda, qué lo despertó, y un informe de energía

**Información:** **34** ficha técnica completa: fabricante, modelo, serie, placa, BIOS, TPM, procesador, cada módulo de RAM (marca, tipo, velocidad, ranura), discos (salud, temperatura, desgaste, horas), tarjetas gráficas, pantallas, red, batería (ciclos y desgaste), cámara, Bluetooth e impresoras. Se guarda en HTML, en JSON y en una tabla de Excel con todos los equipos revisados · **87** historial de análisis: compara dos revisiones y muestra qué se arregló y qué empeoró · **88** informes de energía: batería, consumo (60 s) y estudio de suspensión · **35** batería · **36** activación · **37** contraseñas WiFi · **50** clave de producto de Windows · **51** lista de programas instalados (se guarda en un archivo) · **55** historial de fallos: pantallas azules con su causa probable, apagados inesperados, errores del disco y programas que se cierran solos · **63** activación de Office (avisa si es una activación no original). Las claves y contraseñas solo se muestran en pantalla, nunca se guardan.

**Herramientas de técnico (nuevas en v1.1)**

*Seguridad*
- **65** BitLocker: estado de cada disco y su clave de recuperación de 48 números. Puede mostrarla o guardarla en una USB (nunca en el log) y reanudar la protección si está suspendida
- **66** Escritorio remoto: activarlo (con autenticación a nivel de red y firewall) o desactivarlo. Avisa si la edición es Home
- **67** Contraseñas guardadas de Windows: lista y borra las que estén mal (carpetas de red, Outlook, Teams)
- **68** Historial de memorias y discos USB: cuáles se conectaron, la primera y la última vez

*Red*
- **69** Escanear la red local: IP, nombre, MAC y tipo probable (router, celular, impresora, TV). Tarda menos de 1 minuto
- **70** Datos de red: IP, máscara, puerta de enlace, DNS, MAC, velocidad, señal WiFi e IP pública. Se pueden copiar al portapapeles
- **71** Pasar redes WiFi a otro equipo: exportar con contraseñas a una USB e importarlas en el nuevo
- **72** Unidades de red (`Z:` = `\\SERVIDOR\Carpeta`, con usuario y contraseña) y compartir o dejar de compartir carpetas de este equipo

*Reparación*
- **73** Arranque de Windows: guarda una copia y reconstruye los archivos de inicio (suspende BitLocker por un reinicio), activa el entorno de recuperación y trae una guía para cuando Windows no arranca
- **74** Tienda de Microsoft: limpiar su caché, reinstalarla o volver a registrar todas las apps
- **75** Office: reparación rápida o en línea, Outlook en modo seguro y restablecer su vista
- **76** Audio: reinicia los servicios de sonido, quita el silencio y sube el volumen si está en cero
- **77** Dispositivos fantasma: quita los que ya no están conectados (Windows 10 2004 o superior)
- **78** Perfil temporal: recupera el perfil original `.bak` (guarda una copia del registro antes). Hay que hacerlo desde **otra** cuenta de administrador

*Programas e información*
- **79** Desinstalar programas: busca por nombre y desinstala con winget o con el desinstalador del programa
- **80** Caché de Teams y Outlook: no borra correos, chats ni contactos; Teams pedirá iniciar sesión de nuevo
- **81** BIOS: versión, fecha, número de serie, arranque seguro, TPM y la página de soporte del fabricante
- **82** Encendidos y apagados de los últimos 30 días, con los inesperados y su posible causa

*Técnico*
- **83** Migrar a otro equipo: en el viejo guarda en una USB la lista de programas (y su reinstalación con winget), las redes WiFi, impresoras, unidades de red, drivers y archivos; en el nuevo lo restaura todo sin reemplazar archivos existentes
- **84** Hoja de servicio: con el cliente, el problema, las tareas hechas en la sesión, el estado antes y después y espacio para firmas. Se abre en el navegador para imprimirla o guardarla en PDF

**Otros:** **38** mantenimiento semanal automático · **39** modo simulación · **40** carpeta de informes · **41** opciones avanzadas · **42** este manual · **52** reiniciar en modo seguro, BIOS u opciones avanzadas (y volver a normal) · **53** atajos a 22 herramientas de Windows (dispositivos, eventos, discos, servicios…)

> Si usas el **modo seguro (52)**, el equipo arrancará así cada vez hasta que vuelvas a normal con **52 → 3**. El menú muestra un aviso mientras esté activo.

## 4. El informe

Las opciones **1**, **2** y **3** terminan con un informe que se abre en el navegador y se guarda en `Escritorio\MG Toolkit - Informes`.

- **Puntuación de 0 a 100:** 90 o más = excelente · 75 a 89 = bueno · 50 a 74 = regular · menos de 50 = malo. Solo cuenta lo que se puede arreglar con software.
- **Notas y sugerencias** (no bajan la puntuación): hardware, historial de los últimos 30 días (apagados inesperados, pantallas azules), activación, drivers del fabricante, archivo hosts y proxy.
- **Lo que falta para tener Windows al 100%**, con la solución de cada problema.
- **Programas que faltan**, con cómo instalarlos.
- **Ficha técnica** completa del equipo.
- **Seguridad** con la tabla de puertos abiertos.
- **Estabilidad**: gráfica del índice de confiabilidad de Windows de los últimos 30 días, con los días que hubo fallos.
- **Rendimiento**: resultado de la opción 86 y enlaces a los informes de energía.
- **Historial**: gráfica de la puntuación y comparación con el análisis anterior.
- **Diagnóstico completo** con filtros por estado y buscador.

El informe tiene modo claro y oscuro y un botón para imprimirlo o guardarlo en PDF. Cada análisis se guarda en `ProgramData\MGToolkit\Historial` (los 60 más recientes).

**Inventario de varios equipos:** si ejecutas MG Toolkit desde una **USB**, la ficha (JSON), `inventario_equipos.csv` y `comparativa_rendimiento.csv` se guardan en la carpeta `MG Toolkit - Inventario` de la USB, así juntas los datos de todos los equipos que revisas. Si no, se guardan en la carpeta de informes.

Un disco mecánico (HDD), poca RAM o una batería gastada no se arreglan con ningún programa: el informe indica qué pieza cambiar.

## 5. Seguridad y cómo deshacer

**Lo que protege:**
- Crea un punto de restauración antes de los cambios grandes.
- Las acciones delicadas (red, firewall, reinicios) siempre preguntan, aunque elijas `T`.
- Nunca borra documentos ni fotos, ni desactiva el antivirus o las actualizaciones.
- Todo queda anotado en un registro (log) en la carpeta de informes.

**Cómo deshacer:**

| Cambio | Cómo deshacerlo |
|---|---|
| Velocidad, efectos visuales, telemetría, anuncios, Bing, Copilot, widgets, Edge | Opción **17** |
| Un programa de inicio | Opción **12** → `A número` |
| Un servicio | Opción **14** → `número A` |
| Inicio rápido | Opción **62** otra vez |
| Un dispositivo que ya no despierta el equipo | Administrador de dispositivos → el dispositivo → Administración de energía |
| Cualquier otro cambio | `Win` + `R` → escribe `rstrui` → elige el punto **"MG Toolkit"** |

## 6. Windows 7 y 8

El programa detecta la versión de Windows y se adapta solo. En las versiones antiguas, algunas funciones no existen y el programa lo avisa:

| Función | Windows 7 | Windows 8 / 8.1 |
|---|---|---|
| Reparar Windows (opción 25) | Solo SFC (DISM no existe) | Completo |
| Optimizar disco (27) | Solo analiza, para no desgastar un SSD | Completo |
| Antivirus (21) | Usa Microsoft Security Essentials, si está instalado | Defender |
| Quitar apps basura (9) | No aplica (no hay Tienda) | Sí |
| Respaldar drivers (24) | No: descárgalos de la web del fabricante | Solo 8.1 |
| Actualizar e instalar programas (19, 20) | Muestra los enlaces de descarga | Muestra los enlaces de descarga |
| Reporte de batería y de WiFi | No | Sí |
| Entrar a la BIOS / opciones avanzadas (52) | No: pulsa F2, Supr o F8 al encender | Sí |
| Clave de producto en la BIOS (50) | No (se muestra la instalada) | Sí |
| Inicio rápido (62) | No existe | Sí |
| Historial USB (68) | Sin fechas, solo los dispositivos | Con fechas |
| Reparar la Tienda (74) | No aplica (no hay Tienda) | Sí |
| Quitar dispositivos fantasma (77) | Solo los muestra en el Administrador de dispositivos | Lo mismo (quitar necesita Windows 10 2004+) |
| Desinstalar con winget (79), reinstalar programas al migrar (83) | Usa el desinstalador del programa / la lista en texto | Igual |
| Reconstruir el arranque con BitLocker activo (73) | Suspende BitLocker a mano antes | Sí |
| Privacidad (15) | Solo telemetría y teclado (no hay anuncios, Bing, Copilot ni widgets) | Telemetría, anuncios y teclado |
| Ficha técnica (34) | Sin salud ni desgaste de discos | Completa |
| Estudio de suspensión (88) | No | Solo 8.1, en equipos con espera moderna |

> **Windows 7 y 8 ya no reciben parches de seguridad.** El informe lo marca como problema crítico y recomienda pasar a Windows 11 si el equipo es compatible.

## 7. Mantenimiento semanal (opción 38)

Una vez por semana borra temporales y hace un análisis rápido de virus, sin cerrar programas ni reiniciar. Si el equipo está apagado a la hora programada, lo hace al encenderlo. Se desactiva con la misma opción.

## 8. Problemas comunes

- **"Windows protegió su PC":** pulsa **Más información** → **Ejecutar de todas formas**.
- **La ventana se cierra al abrir:** pulsaste "No" al pedir permisos. Ábrelo de nuevo y pulsa **Sí**.
- **Una tarea dice "aviso":** suele ser normal (un archivo en uso). El detalle está en el log (opción **40**).
- **No hay internet después de la opción 28:** reinicia el equipo.
- **La RAM se vuelve a llenar:** es normal, Windows la usa como caché. Si el equipo va lento, el informe dirá si falta RAM.

## 9. Interfaz gráfica y línea de comandos (nuevo en v1.4)

### Interfaz gráfica

Abre el programa con `"MG Toolkit.bat" --gui`. La ventana tiene:

| Zona | Qué hace |
|---|---|
| Lista izquierda | Secciones del menú. "Todas las opciones" muestra el conjunto completo. |
| Buscador | Filtra por texto del nombre de la opción o por su número. |
| Tabla | Número, descripción y sección de cada opción. Doble clic ejecuta la opción. |
| Ejecutar opción | Abre la herramienta en su propia ventana de consola. Las preguntas se responden ahí. |
| Ejecutar en simulación | Igual que la anterior, pero sin hacer cambios (equivale a `--dry-run`). |
| Ver manual / Abrir informes | Abren `MANUAL.md` y la carpeta `MG Toolkit - Informes` del Escritorio. |

La interfaz no duplica la lógica: cada botón lanza la misma opción que el menú de consola.

### Ejecutar una sola opción

Para ejecutar una opción concreta sin pasar por el menú:

```bat
"MG Toolkit.bat" --opcion 16
"MG Toolkit.bat" --opcion 4 --dry-run
```

El programa ejecuta esa opción, espera a que pulses ENTER y se cierra. Con `--dry-run` no cambia nada. Los números válidos son los de la tabla del menú (1 a 90, sin el 0).

### Resumen de argumentos

| Argumento | Efecto |
|---|---|
| (ninguno) | Menú de consola. |
| `--gui` | Interfaz gráfica. |
| `--opcion N` | Ejecuta la opción N y sale. |
| `--dry-run` | Modo simulación: muestra lo que haría, sin cambiar nada. |
| `--mantenimiento` | Mantenimiento semanal sin menú (lo usa la tarea programada). |
| `--continuar-100` | Reanuda "Dejar al 100%" después de un reinicio. |