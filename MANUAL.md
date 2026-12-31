# Manual de MG Toolkit

**Herramientas de Limpieza y Optimización de Windows** · v2.0.0 · Creado por **Matthew Garay**

Funciona en **Windows 7, 8, 8.1, 10 y 11**.

---

## 1. Cómo usarlo

1. Haz doble clic en `MG Toolkit.bat` y pulsa **Sí** cuando Windows pida permiso.
2. Escribe el **número** de una opción y pulsa `ENTER`.
3. Al terminar, pulsa `ENTER` y vuelves al **menú principal**, también desde los submenús (opciones avanzadas y atajos). Para salir escribe `0`.
4. Para **cancelar** una tarea larga (CHKDSK, antivirus, DISM…), pulsa `Ctrl+C`: se detiene lo que se estaba ejecutando, los pasos que faltan se saltan y vuelves al menú. El programa no se cierra.

Si algo falla de forma inesperada, el programa muestra el error y vuelve al menú principal en vez de cerrarse. El detalle queda en el log (opción **87**).

Cuando el programa pregunta, responde:

| Escribe | Significa |
|---|---|
| `S` / `N` | Sí / No |
| `T` | Sí a **todo** lo que queda, sin volver a preguntar |
| `1,3,5` | Varios números de una lista |

> **Primera vez en un equipo:** activa el **modo simulación (86)**. Muestra lo que haría sin cambiar nada.

## 2. Qué opción usar

| Situación | Opciones |
|---|---|
| Dejar el equipo perfecto sin estar encima | **1** (arregla, reinicia y sigue solo hasta llegar a 100) |
| PC lenta | **4** para ver la causa, luego **2** (preguntando) o **3** (automático) |
| Mantenimiento de un cliente | **3**: lo hace todo solo (30 a 90 min) y entrega un informe |
| Antes de formatear | **42** archivos → **43** drivers → **55** claves WiFi → **56** clave de Windows → **57** lista de programas |
| Después de formatear | **43** drivers → **24** actualizaciones → **27** drivers faltantes → **26** programas → **10** apps basura |
| Virus | **40** (si alguno "no se pudo eliminar", usa el análisis sin conexión) |
| Publicidad o páginas que llevan a otro sitio | **40** → **32** → **33** → **34** |
| Internet lento | **30** para ver la causa → **31** si el DNS es lento |
| "Conexión no segura" en todas las páginas | **35** (hora incorrecta) |
| Sin internet | **30** → **67** y reinicia |
| Virus que no se deja borrar | **90** → modo seguro → **40** |
| ¿Puede pasar a Windows 11? | **28** |
| Se apaga solo o pantallas azules | **58** para ver la causa → **73** → **72** |
| Algo no funciona (sonido, WiFi, USB) | **73** (dispositivos sin driver) |
| No encuentra archivos o el menú Inicio no busca | **74** |
| Iconos en blanco | **75** |
| No se suspende o se enciende solo | **76** |
| Fallos raros que no se van al apagar | **23** (desactivar inicio rápido) y reiniciar |
| Impresora trabada | **69** |
| Windows Update falla | **68** → reiniciar → **24** |
| Disco lleno | **11** para ver qué ocupa → **5** → **12** → **8** |
| Pantallas azules | **4** → **64** → **65** → **72** |
| Cambio de equipo del cliente | En el viejo **83 → 1**; en el nuevo **83 → 2** |
| Entregar el equipo al cliente | **84** (hoja de servicio para imprimir o guardar en PDF) |
| Se apaga o reinicia solo | **61** para ver cuándo y por qué → **58** → **53** |
| Sin sonido | **80** |
| Escritorio vacío / "perfil temporal" | **82** (desde otra cuenta de administrador) |
| Outlook o Teams fallan | **13** → **79** |
| La Tienda o la Calculadora no abren | **78** |
| Antes de cambiar BIOS, disco o placa | **45** (guardar la clave de BitLocker) |
| Pide contraseña una y otra vez (red, Outlook) | **47** |
| Puerto COM ocupado o USB que no se reconoce | **81** |
| Quién está conectado a la red | **36** |
| Conectar `Z:` a una carpeta del servidor | **39** |
| Datos completos del equipo (marca, modelo, piezas, serie) | **50** |
| Quitar telemetría, anuncios, Bing, Copilot y widgets | **19** (se deshace con **21**) |
| Revisar puertos abiertos, SMBv1, Escritorio remoto y cuentas | **49** |
| Saber si un equipo es rápido o lento comparado con otros | **22** |
| Ver qué mejoró desde la visita anterior | **62** |
| La batería dura poco o gasta en suspensión | **63** |
| Ver si un disco va a fallar | **51** (desgaste, errores y temperatura de cada disco) |
| El equipo se calienta o se apaga solo por calor | **52** |

## 3. Las opciones

**Hacer todo (terminan con un informe)**
- **1** **Dejar al 100%**: revisa, hace el mantenimiento completo, arregla cada pendiente, **reinicia solo y continúa al iniciar sesión** hasta que no quede nada que el software pueda arreglar (máximo 5 rondas). Después de cada reinicio hay 15 segundos para cancelar con la tecla `C`. Si se interrumpe, la opción 100 lo retoma donde se quedó. Incluye limpieza de navegadores y papelera, cierre de procesos innecesarios, los ajustes de velocidad de la opción 89 que no necesitan preguntar y el reinicio de servicios trabados
- **92** **Acelerar inteligente**: revisa qué frena al equipo, propone un perfil (PC vieja, laptop o moderna) que puedes cambiar, aplica solo lo útil para ese perfil y muestra el antes y el después. Lo de hardware (SSD, RAM, pasta térmica, XMP en la BIOS) queda como recomendación. Puede reiniciar y medir el encendido solo. Todo se deshace con la opción **21**. Si hay **dos antivirus activos**, ofrece desinstalar el que no es de Microsoft (Defender se activa solo) y, si quedan restos, indica la herramienta oficial de limpieza del fabricante
- Las opciones **1**, **3** y **92** muestran cada paso en vivo en la ventana; el botón **Cancelar** equivale a Ctrl+C. Las preguntas aparecen como cuadros dentro de la ventana (Sí, No o Sí a todo, o un campo de texto)
- **2** Todo preguntando: hace el mantenimiento completo y pregunta antes de cada paso (S = sí, N = no, T = sí a todo lo que queda)
- **3** Todo automático: el mismo mantenimiento, sin preguntar nada; al final abre el informe
- **4** Solo revisar: diagnóstico completo sin cambiar nada; abre el informe con la puntuación, la ficha técnica, la seguridad y el historial
- Todos muestran una barra de progreso ("Paso 3 de 12") y terminan con un panel de **antes y después** en colores

**Limpieza**
- **5** Temporales y basura (solo archivos de más de 1 día), más el **Liberador de espacio de Windows** en automático: restos de actualizaciones, instaladores, registros y Optimización de entrega. No toca los archivos de "Restablecer este PC" ni los drivers anteriores. `Windows.old` solo se borra si respondes que sí. También lo usan las opciones 1 y 3
- **6** Caché de navegadores (no borra contraseñas ni favoritos)
- **7** Vaciar la papelera
- **8** Hibernación (libera varios GB)
- **9** Buscar archivos grandes (solo muestra, no borra)
- **10** Quitar apps basura de fábrica (se pueden reinstalar desde la Tienda)
- **11** Ver qué ocupa el disco: carpetas ordenadas por tamaño. Escribe un número para entrar en una carpeta, o `A 3` para abrirla
- **12** Buscar archivos duplicados (solo muestra la lista, no borra nada)

**Velocidad**
- **92** Acelerar inteligente: ver arriba, en "Hacer todo"
- **14** Acelerar el equipo: mide el equipo **antes**, aplica los cambios y vuelve a medir **después** (con la misma prueba de rendimiento de la opción 22). Cambios: plan de máximo rendimiento, CPU al 100 %, efectos visuales en modo rendimiento, apps en segundo plano apagadas, ahorro de memoria en Edge y Chrome (las pestañas inactivas dejan de ocupar RAM), Chrome sin seguir en segundo plano, y entrega de actualizaciones solo desde Microsoft (no usa tu red para pasarlas a otras PCs). En **SSD**: SysMain apagado y TRIM activado. En **disco mecánico (HDD)**: la búsqueda de Windows pasa a manual. Todo se guarda y la opción **21** lo deshace. Edge y Chrome muestran "administrado por su organización": es el ajuste, no un problema

**Acelerar y diagnosticar** (nuevas)
- **94** Disco al 100 %: mide 60 segundos, cada segundo muestra el % de disco, la paginación de memoria y el proceso con más actividad. Guarda un reporte de texto en el Escritorio y da un veredicto: si la paginación es alta, la causa es la RAM llena; si no, el proceso que más E/S usa (ojo: la E/S por proceso también cuenta comunicación interna, por eso se mira junto con la paginación)
- **95** Quitar del inicio el software de relleno conocido (asistentes de navegador, actualizadores de Adobe, CCleaner, Spotify). Pide confirmación. Se deshace con **21**
- **96** Extensiones de Chrome, Edge y VS Code: cuántas hay, cuánto ocupan en disco y cuánta RAM usan sus procesos. La RAM por extensión individual la muestra el Administrador de tareas de Chrome o Edge
- **97** Antivirus fuera de horario: Defender analiza a las 03:00 y solo con el equipo inactivo. No cambia la protección en tiempo real y no excluye carpetas. Se deshace con **21**
- **15** Liberar RAM
- **16** Programas de inicio (`D 3` desactiva el 3, `A 3` lo reactiva)
- **17** Qué programas consumen más (solo mira: no cambia nada)
- **18** Servicios sin uso (`3 M` manual, `3 D` deshabilitar, `3 A` volver a automático)
- **19** Quitar telemetría, anuncios y molestias. Muestra qué está activo y eliges qué quitar:
  telemetría y recolección de datos · anuncios, sugerencias y apps que se instalan solas · búsqueda de Bing en el menú Inicio · Copilot y Recall · widgets, noticias y chat · grabación de juegos en segundo plano · Edge en segundo plano y sus sugerencias · aviso de Teclas especiales y extensiones de archivo ocultas.
  Guarda el valor original de cada ajuste y **21** lo deja exactamente como estaba. No toca el antivirus, Windows Update, la Tienda ni el informe de errores
- **20** Medir velocidad del disco (LENTO = disco mecánico)
- **21** **Deshacer** los cambios de velocidad y de privacidad. La prioridad, los servicios y el inicio vuelven a su valor anterior; la energía, los efectos visuales y los juegos vuelven a valores fijos de Windows, porque no se guardan antes de cambiarlos
- **22** Pruebas de rendimiento: procesador (un núcleo y todos), memoria RAM (velocidad y tiempo de respuesta) y disco. Da un **índice MG** comparable entre equipos (1000 = laptop de gama media de 2023 con Ryzen 5 y DDR5) y una tabla con todos los equipos medidos
- **23** Inicio rápido de Windows: activarlo o desactivarlo (desactivado, "Apagar" apaga del todo)

**Actualizar e instalar**
- **24** Actualizaciones de Windows
- **25** Actualizar programas
- **26** Instalar programas básicos (Chrome, 7-Zip, VLC, AnyDesk…)
- **27** Actualizar drivers desde Windows Update (eliges cuáles; crea un punto de restauración antes)
- **28** Compatibilidad con Windows 11: revisa procesador, RAM, disco, UEFI, arranque seguro y TPM, y dice qué se puede arreglar en la BIOS

**Red e internet**
- **30** Probar internet: router, pérdida de paquetes, DNS y velocidad de descarga, con el diagnóstico
- **31** Cambiar DNS a Cloudflare o Google, o volver a automático (no toca equipos con IP fija)
- **32** Programas conectados a internet (marca en amarillo los que están en carpetas sospechosas)
- **33** Revisar el archivo hosts y restaurarlo si un virus lo cambió (guarda una copia)
- **34** Quitar el proxy que pone la publicidad (adware)
- **35** Sincronizar la hora

**Seguridad y respaldo**
- **40** Buscar virus (rápido, completo o sin conexión)
- **41** Punto de restauración
- **42** Respaldar archivos a una USB (solo copia, nunca borra)
- **43** Respaldar o restaurar drivers
- **44** Cuentas de usuario: quién es administrador, cuentas activas y último inicio. Ofrece desactivar la cuenta de invitado
- **49** Seguridad avanzada: cifrado BitLocker, SMBv1 (el protocolo de WannaCry), Escritorio remoto sin autenticación a nivel de red, administradores, cuenta Administrador integrada, cuentas sin contraseña obligatoria y puertos abiertos con el programa que los abre. Ofrece corregir lo que se puede
- **93** Buscar malware escondido: revisa programas de inicio, tareas programadas, servicios, exclusiones y políticas que apagan Microsoft Defender, escondites avanzados (programas secuestrados, WMI, Winlogon, AppInit_DLLs), DNS fijo desconocido y proxy automático, programas de control remoto (avisa si AnyDesk tiene acceso sin vigilancia), cuentas de administrador ocultas o extra, y las extensiones, notificaciones, buscador y página de inicio de Chrome, Edge y Brave de todos los usuarios, y los accesos directos de los navegadores. Marca lo que usa trucos de virus (PowerShell oculto, scripts VBS o JS, programas en temporales, Descargas o sueltos en AppData, doble extensión, sin firma digital), las extensiones que pueden desviar la navegación (proxy, administrar otras extensiones, comunicarse con programas del equipo) y las políticas que imponen página de inicio, buscador o extensiones (así trabaja el adware). No borra nada: lo que elijas se **desactiva** y se recupera con la opción **21** (los programas de inicio, con la **16**). Los accesos directos con una página pegada se reparan solos (la **21** los deja como estaban). Las extensiones, los sitios con notificaciones, el buscador y la página de inicio se cambian desde el navegador, que se abre en la página de ajustes correspondiente. Escribe **C** para desactivar todo lo que sale en rojo. Los programas de control remoto se desinstalan con la **29**. Las suscripciones WMI quitadas no se pueden deshacer, pero quedan anotadas en el registro. Después conviene un análisis completo de virus (**40**)

**Reparación**
- **64** Reparar archivos de Windows (DISM + SFC)
- **65** Revisar errores del disco (CHKDSK)
- **66** Optimizar el disco
- **67** Reparar internet (corta la conexión unos segundos; no borra una IP fija)
- **68** Reparar Windows Update
- **69** Destrabar la impresora
- **70** Reiniciar servicios trabados (audio, impresión, red)
- **71** Restablecer el firewall (borra las reglas de los programas)
- **72** Probar la memoria RAM (reinicia el equipo)
- **73** Dispositivos con problemas: los que no tienen driver o fallan, con su ID para buscar el driver
- **74** Reparar la búsqueda de Windows (reconstruye el índice; tarda unas horas en segundo plano)
- **75** Reparar iconos en blanco o equivocados (el escritorio parpadea unos segundos)
- **76** Problemas de suspensión: qué impide que se suspenda, qué lo despertó, y un informe de energía

**Información:** **50** ficha técnica completa: fabricante, modelo, serie, placa, BIOS, TPM, procesador, cada módulo de RAM (marca, tipo, velocidad, ranura), discos (salud, temperatura, desgaste, horas), tarjetas gráficas, pantallas, red, batería (ciclos y desgaste), cámara, Bluetooth e impresoras. Se guarda en HTML, en JSON y en una tabla de Excel con todos los equipos revisados · **62** historial de análisis: compara dos revisiones y muestra qué se arregló y qué empeoró · **63** informes de energía: batería, consumo (60 s) y estudio de suspensión · **53** batería · **54** activación · **55** contraseñas WiFi · **56** clave de producto de Windows · **57** lista de programas instalados (se guarda en un archivo) · **58** historial de fallos: pantallas azules con su causa probable, apagados inesperados, errores del disco y programas que se cierran solos · **59** activación de Office (avisa si es una activación no original). Las claves y contraseñas solo se muestran en pantalla, nunca se guardan.
- **51** Salud del disco (SMART): estado de cada disco, desgaste, horas de uso y errores de lectura o escritura. Si Windows marca un disco como fallando, lo muestra en rojo y pide respaldar ya.
- **52** Temperaturas: procesador y gráfica, cuando Windows las informa (la gráfica NVIDIA se lee con su programa instalado), y la temperatura de cada disco. Lo que el equipo no informa aparece como "no disponible".

**Herramientas de técnico (nuevas en v1.1)**

*Seguridad*
- **45** BitLocker: estado de cada disco y su clave de recuperación de 48 números. Puede mostrarla o guardarla en una USB (nunca en el log) y reanudar la protección si está suspendida
- **46** Escritorio remoto: activarlo (con autenticación a nivel de red y firewall) o desactivarlo. Avisa si la edición es Home
- **47** Contraseñas guardadas de Windows: lista y borra las que estén mal (carpetas de red, Outlook, Teams)
- **48** Historial de memorias y discos USB: cuáles se conectaron, la primera y la última vez

*Red*
- **36** Escanear la red local: IP, nombre, MAC y tipo probable (router, celular, impresora, TV). Tarda menos de 1 minuto
- **37** Datos de red: IP, máscara, puerta de enlace, DNS, MAC, velocidad, señal WiFi e IP pública. Se pueden copiar al portapapeles
- **38** Pasar redes WiFi a otro equipo: exportar con contraseñas a una USB e importarlas en el nuevo
- **39** Unidades de red (`Z:` = `\\SERVIDOR\Carpeta`, con usuario y contraseña) y compartir o dejar de compartir carpetas de este equipo

*Reparación*
- **77** Arranque de Windows: guarda una copia y reconstruye los archivos de inicio (suspende BitLocker por un reinicio), activa el entorno de recuperación y trae una guía para cuando Windows no arranca
- **78** Tienda de Microsoft: limpiar su caché, reinstalarla o volver a registrar todas las apps
- **79** Office: reparación rápida o en línea, Outlook en modo seguro y restablecer su vista
- **80** Audio: reinicia los servicios de sonido, quita el silencio y sube el volumen si está en cero
- **81** Dispositivos fantasma: quita los que ya no están conectados (Windows 10 2004 o superior)
- **82** Perfil temporal: recupera el perfil original `.bak` (guarda una copia del registro antes). Hay que hacerlo desde **otra** cuenta de administrador

*Programas e información*
- **29** Desinstalar programas: busca por nombre y desinstala con winget o con el desinstalador del programa
- **13** Caché de Teams y Outlook: no borra correos, chats ni contactos; Teams pedirá iniciar sesión de nuevo
- **60** BIOS: versión, fecha, número de serie, arranque seguro, TPM y la página de soporte del fabricante
- **61** Encendidos y apagados de los últimos 30 días, con los inesperados y su posible causa

*Técnico*
- **83** Migrar a otro equipo: en el viejo guarda en una USB la lista de programas (y su reinstalación con winget), las redes WiFi, impresoras, unidades de red, drivers y archivos; en el nuevo lo restaura todo sin reemplazar archivos existentes
- **84** Hoja de servicio: con el cliente, el problema, las tareas hechas en la sesión, el estado antes y después y espacio para firmas. Se abre en el navegador para imprimirla o guardarla en PDF

**Otros:** **85** mantenimiento semanal automático · **86** modo simulación · **87** carpeta de informes · **88** opciones avanzadas · **89** este manual · **90** reiniciar en modo seguro, BIOS u opciones avanzadas (y volver a normal) · **91** atajos a 22 herramientas de Windows (dispositivos, eventos, discos, servicios…)

> Si usas el **modo seguro (90)**, el equipo arrancará así cada vez hasta que vuelvas a normal con **88 → 3**. El menú muestra un aviso mientras esté activo.

## 4. El informe

Las opciones **2**, **3** y **4** terminan con un informe que se abre en el navegador y se guarda en `Escritorio\MG Toolkit - Informes`.

- **Puntuación de 0 a 100:** 90 o más = excelente · 75 a 89 = bueno · 50 a 74 = regular · menos de 50 = malo. Solo cuenta lo que se puede arreglar con software.
- **Notas y sugerencias** (no bajan la puntuación): hardware, historial de los últimos 30 días (apagados inesperados, pantallas azules), activación, drivers del fabricante, archivo hosts y proxy.
- **Lo que falta para tener Windows al 100%**, con la solución de cada problema.
- **Programas que faltan**, con cómo instalarlos.
- **Ficha técnica** completa del equipo.
- **Seguridad** con la tabla de puertos abiertos.
- **Estabilidad**: gráfica del índice de confiabilidad de Windows de los últimos 30 días, con los días que hubo fallos.
- **Rendimiento**: resultado de la opción 22 y enlaces a los informes de energía.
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
| Velocidad, efectos visuales, telemetría, anuncios, Bing, Copilot, widgets, Edge | Opción **21** |
| Un programa de inicio | Opción **16** → `A número` |
| Un servicio | Opción **18** → `número A` |
| Inicio rápido | Opción **23** otra vez |
| Un dispositivo que ya no despierta el equipo | Administrador de dispositivos → el dispositivo → Administración de energía |
| Cualquier otro cambio | `Win` + `R` → escribe `rstrui` → elige el punto **"MG Toolkit"** |

## 6. Windows 7 y 8

El programa detecta la versión de Windows y se adapta solo. En las versiones antiguas, algunas funciones no existen y el programa lo avisa:

| Función | Windows 7 | Windows 8 / 8.1 |
|---|---|---|
| Reparar Windows (opción 64) | Solo SFC (DISM no existe) | Completo |
| Optimizar disco (66) | Solo analiza, para no desgastar un SSD | Completo |
| Antivirus (40) | Usa Microsoft Security Essentials, si está instalado | Defender |
| Quitar apps basura (10) | No aplica (no hay Tienda) | Sí |
| Respaldar drivers (43) | No: descárgalos de la web del fabricante | Solo 8.1 |
| Actualizar e instalar programas (25, 26) | Muestra los enlaces de descarga | Muestra los enlaces de descarga |
| Reporte de batería y de WiFi | No | Sí |
| Entrar a la BIOS / opciones avanzadas (90) | No: pulsa F2, Supr o F8 al encender | Sí |
| Clave de producto en la BIOS (56) | No (se muestra la instalada) | Sí |
| Inicio rápido (23) | No existe | Sí |
| Historial USB (48) | Sin fechas, solo los dispositivos | Con fechas |
| Reparar la Tienda (78) | No aplica (no hay Tienda) | Sí |
| Quitar dispositivos fantasma (81) | Solo los muestra en el Administrador de dispositivos | Lo mismo (quitar necesita Windows 10 2004+) |
| Desinstalar con winget (29), reinstalar programas al migrar (83) | Usa el desinstalador del programa / la lista en texto | Igual |
| Reconstruir el arranque con BitLocker activo (77) | Suspende BitLocker a mano antes | Sí |
| Privacidad (19) | Solo telemetría y teclado (no hay anuncios, Bing, Copilot ni widgets) | Telemetría, anuncios y teclado |
| Ficha técnica (50) | Sin salud ni desgaste de discos | Completa |
| Estudio de suspensión (76) | No | Solo 8.1, en equipos con espera moderna |

> **Windows 7 y 8 ya no reciben parches de seguridad.** El informe lo marca como problema crítico y recomienda pasar a Windows 11 si el equipo es compatible.

## 7. Mantenimiento semanal (opción 83)

Una vez por semana borra temporales y hace un análisis rápido de virus, sin cerrar programas ni reiniciar. Si el equipo está apagado a la hora programada, lo hace al encenderlo. Se desactiva con la misma opción.

## 8. Problemas comunes

- **"Windows protegió su PC":** pulsa **Más información** → **Ejecutar de todas formas**.
- **La ventana se cierra al abrir:** pulsaste "No" al pedir permisos. Ábrelo de nuevo y pulsa **Sí**.
- **Una tarea dice "aviso":** suele ser normal (un archivo en uso). El detalle está en el log (opción **87**).
- **No hay internet después de la opción 65:** reinicia el equipo.
- **La RAM se vuelve a llenar:** es normal, Windows la usa como caché. Si el equipo va lento, el informe dirá si falta RAM.

## 9. La ventana y la línea de comandos

### La ventana

Es lo que se abre con doble clic en `MG Toolkit.bat`. Sigue el tema claro u oscuro de Windows.

| Zona | Qué hace |
|---|---|
| Inicio | Espacio libre, RAM en uso y la puntuación del último análisis. Debajo, las formas de empezar: **Dejar al 100%**, **Solo revisar**, **Acelerar inteligente** y **Modo guiado**. Un clic en cualquiera la abre. |
| Secciones (izquierda) | Las mismas del menú de consola, con cuántas herramientas tiene cada una. |
| Lista | Cada herramienta con su número y una línea que explica qué hace (sale de este manual: si `MANUAL.md` no está junto al `.bat`, la lista muestra solo los títulos). Doble clic o `Enter` la abre. |
| Buscador | Busca en títulos y descripciones sin importar los acentos: *bateria* encuentra *Batería*. Si escribes un número y pulsas `Enter`, abre esa opción. `Esc` lo borra; `Ctrl+F` vuelve a él. |
| Ejecutar | Corre la herramienta dentro de esta misma ventana, sin abrir otra consola. Lo que hace aparece en la página de actividad y, si pregunta algo, se responde en un cuadro. Al pulsar **Volver** regresas a la lista para elegir otra. |
| Probar sin cambiar nada | Igual, en modo simulación (`--dry-run`): muestra lo que haría, sin aplicarlo. |
| Pie | Carpeta de informes, este manual y **Menú de consola** (cierra la ventana y abre el menú de texto de siempre). |

La ventana no duplica la lógica: cada herramienta es la misma opción del menú de consola. Las opciones 86, 87 y 89 (simulación, informes y manual) son botones de la ventana; **Opciones avanzadas** (88) se abre en su propia consola, como las demás.

**La ventana y la consola son independientes.** La ventana nunca abre una consola para ejecutar una herramienta, y el menú de consola (`--consola`) no abre ventanas. Las dos formas usan las mismas opciones, pero cada una muestra y pregunta a su manera.

**Página de actividad** (cualquier opción que se ejecuta): muestra el paso actual, el porcentaje y cada acción con un punto de color: verde, salió bien; ámbar, aviso; rojo, error; azul, una pregunta pendiente. Cerrar la ventana mientras trabaja equivale a *Cancelar*: el paso en curso termina y la ventana se cierra. Al terminar muestra el resultado y los botones **Volver**, **Abrir informe** y **Ver registro**.

### Modo guiado

Para quien no sabe por dónde empezar. Eliges lo que le pasa al equipo y la ventana te lleva paso a paso:

- **Mi PC va lenta**, **Me queda poco espacio en el disco**, **Creo que tengo un virus**, **No hay internet o va muy lento**, **Windows o programas fallan** y **Solo quiero revisar, sin cambiar nada**.
- Cada paso es una opción normal del menú, con su descripción de este manual. Antes de hacerlo puedes **probarlo sin cambiar nada**, **ejecutarlo** o **saltarlo**. Al terminar, la guía dice cuántos pasos hiciste.
- Los pasos que cambian algo hacen las mismas preguntas de siempre (Sí, No, Sí a todo).

### El menú de consola

Se abre con doble clic en `MG Toolkit - Consola.bat`, con `--consola` o con el botón *Menú de consola* de la ventana. Tiene lo mismo que la ventana:

- Debajo del título muestra el **último análisis** (puntuación y fecha) o avisa que el equipo todavía no se revisó.
- Escribe el **número** de una opción y `ENTER`, o una **palabra** para buscar (*disco*, *virus*, *impresora*): lista las opciones que coinciden, con la misma explicación que muestra la ventana, y pide el número. La búsqueda no distingue acentos.

### Ejecutar una sola opción

Para ejecutar una opción concreta sin pasar por el menú:

```bat
"MG Toolkit.bat" --opcion 20
"MG Toolkit.bat" --opcion 5 --dry-run
```

El programa ejecuta esa opción, espera a que pulses ENTER y se cierra. Con `--dry-run` no cambia nada. Los números válidos son los del menú (1 a 97, sin el 0).

### Resumen de argumentos

| Argumento | Efecto |
|---|---|
| (ninguno) | La ventana (doble clic). |
| `--consola` | Menú de consola. |
| `--opcion N` | Ejecuta la opción N y sale. |
| `--dry-run` | Modo simulación: muestra lo que haría, sin cambiar nada. |
| `--mantenimiento` | Mantenimiento semanal sin menú (lo usa la tarea programada). |
| `--continuar-100` | Reanuda "Dejar al 100%" después de un reinicio. |
