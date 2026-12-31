# Changelog

## Sin publicar (rediseño v3, fases 0 y 1)

- **Ventana y consola separadas:** la ventana ya no abre una consola por cada herramienta. Las opciones corren dentro de la misma ventana y sus preguntas aparecen como cuadros (Sí, No, Sí a todo y campos de texto). El menú de consola (`--consola`) sigue igual y no abre ventanas.
- **Modo guiado en la ventana:** eliges un problema (PC lenta, poco espacio, virus, internet, Windows) y la guía explica cada paso antes de ejecutarlo. Cada paso se puede probar sin cambiar nada, ejecutar o saltar.
- **Ventana:** se quitó la barra horizontal de la página de inicio, las tarjetas y textos se ajustan al ancho, y el pie ya no habla de ventanas aparte.
- **Correcciones:** al arrancar ya no aparece un error de registro antes de que la ventana exista. Si se pulsa Volver mientras se imprime el resumen, el clic ya no se pierde.
- **README:** sección nueva del modo guiado; el resto del README es el de 2.7.0.

- **Seguridad (fase 1):**
  - La tarea semanal (opción 85) ya no ejecuta una copia en `ProgramData\MGToolkit` si esa carpeta pertenece a otro usuario o si los usuarios normales pueden escribir en ella. Se arregla al programarla.
  - Los datos de `ProgramData` (historial, estado de reanudación, velocidad) solo se leen si la carpeta es segura.
  - La ruta del `.bat` ya no se pone entre comillas simples en la línea de elevación: funciona con rutas como `O'Neil`.
  - La opción 17 (ver consumo) ya no cambia la prioridad de primer plano de Windows. Antes la cambiaba sin dejar respaldo.
  - La opción 21 (deshacer) ahora también devuelve la prioridad, los servicios y el tipo de inicio de los programas de inicio que desactivó.
  - La integridad de memoria (HVCI) sale de las acciones automáticas. El hallazgo de VBS pasa de "arreglable" a "nota": MG Toolkit no la apaga.
  - La contraseña de una carpeta de red se guarda con `CredWrite` en vez de `cmdkey /pass:`, así no aparece en la línea de comandos.
  - Si no se pueden borrar los archivos con claves Wi-Fi exportadas, el programa lo avisa en pantalla en vez de callar.
  - Limpiar carpetas temporales no entra en las uniones (carpetas enlazadas) ni las borra.
- **Pruebas:** 88 pruebas (antes 64), 0 fallos, 1 pendiente. Las nuevas cubren deshacer, simulación, carpetas, la elevación, HVCI, la credencial de red y la validación de `ProgramData`. Las 5 de la ventana comprueban que no se abren consolas y que cada paso del modo guiado es una opción del menú.
- **Probado solo en este equipo, sin administrador:** las pruebas de carpeta de instalación comprueban una carpeta del usuario normal; la protección de `ProgramData` que aplica permisos (`Set-InstallDirSafe`), la tarea semanal y la escritura de la credencial en una sesión elevada no se han probado en Windows real.
- **Pendiente:** la opción 21 aún no guarda la energía, los efectos visuales ni los juegos antes de cambiarlos; siguen con valores fijos. Queda en `tests/Pendientes.Tests.ps1`, que muestra el fallo como PENDIENTE y no cuenta como error.

## 2.7.0

- La ventana ya no usa tarjetas con números grandes: Inicio muestra el estado del equipo como una hoja de datos (disco, memoria y último análisis, con una barra fina) y debajo las tres opciones recomendadas, en la misma lista que el resto de las secciones.
- Nuevo `MG Toolkit - Consola.bat`: abre el menú de texto con doble clic. `MG Toolkit.bat` sigue abriendo la ventana.
- El manual describe por separado las opciones 2, 3 y 4, así que "Solo revisar" también tiene su explicación en la ventana y en la búsqueda de la consola.
- README y CHANGELOG sin emojis ni etiquetas en negritas.

## 2.6.0

- La consola tiene lo mismo que la ventana: buscar por palabra desde el menú (*disco*, *virus*, *impresora*), con la explicación de cada opción y sin importar acentos; el último análisis debajo del título, y los títulos con acentos. Consola y ventana usan las mismas funciones, así que no se desfasan.
- Opciones avanzadas (88) también en la ventana: se abre en su propia consola como las demás herramientas.
- CI: `actions/checkout` pasa a v5 (la v4 usaba Node 20, ya obsoleto).

## 2.5.0

- Ventana nueva, y se abre con doble clic. Página de inicio con el estado del equipo (espacio libre, RAM y última puntuación) y las tres formas de empezar. Secciones con su número de herramientas, y cada herramienta con una línea que explica qué hace, tomada del manual. Buscador sin importar acentos: un número + `Enter` abre esa opción. Botón **Probar sin cambiar nada**. Tema claro u oscuro según Windows, texto nítido en pantallas con escala y misma paleta que el informe HTML. El menú de texto sigue a un clic (*Menú de consola*) o con `--consola`.
- Ventana de progreso rediseñada: porcentaje grande, barra fina, cada acción con un punto de color (bien, aviso, error, pregunta pendiente), resultado final en color y botones **Abrir informe** y **Ver registro**. Cerrarla mientras trabaja cancela la tarea en vez de dejarla huérfana.
- Correcciones: la ventana anterior listaba la opción 86 (simulación), que desde ahí no hacía nada, y la 88 (submenú de consola); en Windows 7 (PowerShell 2.0) `[pscustomobject]` dejaba sin ordenar la lista de programas por RAM.
- Verificación: el CI de GitHub ahora corre las 64 pruebas (antes solo revisaba la sintaxis) y hay pruebas nuevas para la ventana.

## Sin publicar (incluido en 2.5.0)

- **Diagnostico de rendimiento en vivo** (opciones 1, 2 y 3): mide unos 4 segundos la paginacion de memoria y la carga del disco, y dice que proceso tiene mas actividad de archivos.
- Uso de RAM por aplicacion: avisa si navegadores y VS Code consumen mas del 40 % de la RAM, y lista los 4 programas que mas usan.
- Equipos de 8 GB: el limite de programas al inicio baja de 10 a 6, y la RAM de 8 GB se marca como nota (16 GB es la mejora mas notoria).
- SysMain y efectos visuales: se marcan como sugerencia cuando conviene cambiarlos. Son notas: no bajan la puntuacion.
- Opcion 14 ahora es "Acelerar el equipo": además de máximo rendimiento, pone el ahorro de memoria de Edge y Chrome (las pestañas inactivas dejan de ocupar RAM), evita que Chrome siga corriendo al cerrarlo, y en SSD apaga SysMain y activa TRIM. Todo se guarda y la opción 21 lo deshace.

- **Nuevas opciones 94 a 97** (grupo "Acelerar y diagnosticar"): disco al 100 % segundo a segundo con veredicto y reporte (94), quitar del inicio el software de relleno con confirmacion y deshacer (95), extensiones de Chrome, Edge y VS Code con su RAM (96), y analisis de Defender fuera de horario sin excluir carpetas (97).
- **Opcion 14 mide antes y despues** con la prueba de rendimiento de la opcion 22, y en HDD pasa la busqueda de Windows a manual. Tambien desactiva la entrega de actualizaciones entre PCs.
- **Opcion 21 deshace tambien** el inicio, Defender y la busqueda.
- Informe rediseñado: "Que hacer primero" con las 6 prioridades, graficas del disco, antes y despues de la opcion 14, extensiones, y mejor jerarquia visual.
- Correcciones: el informe citaba opciones con la numeracion vieja (22 y 63 en vez de 86 y 88).

## 2.4.0

- Opción 93: revisa también dónde se protegen el malware y los intrusos.
  - Antivirus: exclusiones de Microsoft Defender (marca en rojo el disco entero, carpetas de usuario, Temp o tipos como .exe) y políticas que lo apagan.
  - Escondites avanzados: programas secuestrados (Image File Execution Options y SilentProcessExit), suscripciones WMI, Winlogon (Shell y Userinit) y AppInit_DLLs.
  - Red: DNS fijo en servidores desconocidos y proxy automático (PAC).
  - Control remoto: AnyDesk, TeamViewer, RustDesk, ScreenConnect, UltraViewer y similares, instalados o sueltos en Descargas o el Escritorio. Avisa si AnyDesk tiene acceso sin vigilancia.
  - Cuentas: administradores ocultos, la cuenta Administrador integrada activada y otras cuentas de administrador.
- Opción 93: escribe **C** para desactivar de una vez todo lo marcado en rojo; el resultado entra en el informe.
- La opción 21 deshace también las exclusiones quitadas, las cuentas desactivadas y el DNS. Las suscripciones WMI no se pueden deshacer, pero quedan anotadas en el registro.
- Nueva prueba: avisa si dos funciones tienen el mismo nombre.

## 2.3.0

- Opción 93: ahora también detecta el navegador secuestrado.
  - Sitios con permiso para mandar notificaciones (los avisos falsos de "virus detectado").
  - Buscador, página de inicio y páginas al abrir que apuntan a sitios desconocidos.
  - Accesos directos de Chrome, Edge, Brave, Firefox u Opera con una página pegada. Se reparan solos y la opción 21 los deja como estaban.
  - Lo que el navegador protege (notificaciones, buscador, inicio) se cambia en su propia página de ajustes, que se abre directamente.

## 2.2.0

- Opción 92: con dos antivirus activos ofrece desinstalar el que no es de Microsoft (usa la opción 29 filtrada por fabricante) y nombra la herramienta oficial de limpieza si quedan restos. Nunca toca Microsoft Defender.
- Nueva limpieza profunda con el Liberador de espacio de Windows (cleanmgr /sagerun) en las opciones 5, 1 y 3 y al liberar espacio; Windows.old solo con confirmación.
- Diagnóstico: la búsqueda de Windows Update corre en segundo plano (hilo STA, igual de rápida que la normal) mientras se revisa lo demás; unos 14 s menos.

## 2.1.0

- Nueva opción 93 "Buscar malware escondido": inicio, tareas programadas, servicios, extensiones y políticas de Chrome, Edge y Brave. Desactiva lo elegido con respaldo (opción 21).
- Rendimiento: la RAM y el espacio libre se leen con .NET en vez de WMI (474 ms → 4 ms en cada dibujo del menú); el diagnóstico ya no hace la prueba de carga de CPU ni el muestreo de disco (unos 11 s menos), que quedan para la opción 92.
- El nombre del autor vuelve al encabezado del menú, al título de la consola, a la ventana de progreso y a la interfaz gráfica.
- Corrección: la opción 32 mandaba a la opción 21 para buscar virus; ahora manda a la 40.

## 2.0.0

- Numeracion nueva y ordenada: las opciones van del 1 al 91 en el orden del menu. Antes tenian numeros sueltos (100, 57, 80...).
- Cambio que rompe compatibilidad: si usabas --opcion N en scripts o tareas programadas, revisa los numeros con la tabla de MANUAL.md.
- Menu: linea de ayuda para quien no sabe por donde empezar ("escribe 1").
- Encabezado del menu rediseñado como recuadro. Se quito el nombre del autor de la parte superior y del titulo de la ventana.
- Nueva opcion 51: salud del disco (SMART), con desgaste, errores y temperatura de cada disco.
- Nueva opcion 52: temperaturas de procesador, grafica y discos, cuando el equipo las informa a Windows.
- Manual, README y mensajes del programa actualizados a la nueva numeracion.
- Acelerar inteligente (antes 89) pasa a ser la opcion 92, agregada al final para no volver a mover los demas numeros.

## 1.5.0

- Nueva opción 89 "Acelerar inteligente": detecta qué frena al equipo, aplica solo lo útil según el hardware (PC vieja, laptop o moderna) y mide el antes y el después, incluido el encendido tras reiniciar.
- Nueva ventana de progreso en las opciones 100, 2 y 89: paso actual, barra, cada acción en vivo y botón Cancelar.
- "Dejar al 100%" hace todo el mantenimiento: limpieza de navegadores y papelera, procesos innecesarios, ajustes de velocidad y servicios trabados.
- Los modos automáticos ya no vacían la RAM de los programas, no apagan apps en segundo plano y no fuerzan la CPU al 100 % en laptops.
- Seguridad: la tarea que continúa tras reiniciar ejecuta una copia protegida en ProgramData; nunca se desactivan actualizadores con parches de seguridad.
- Arnés de pruebas en tests/ (reglas de velocidad, antes y después, acciones por perfil, sintaxis, CRLF y ASCII).

## 1.4.0

- Nueva interfaz gráfica ("MG Toolkit.bat" --gui): secciones, buscador, tabla de opciones y botones para ejecutar, simular, ver el manual y abrir los informes.
- Nuevo argumento --opcion N: ejecuta una sola opción y sale al terminar. Se combina con --dry-run.
- La lista de opciones se movió a Get-MenuSecciones, única fuente para el menú de consola y la interfaz gráfica.
- Corrección: la lista de opciones de la interfaz se mostraba como una sola fila combinada.
- Verificación automática en GitHub (sintaxis PowerShell y cobertura del manual).

## 1.3

Números de opción de esa versión (antes de la renumeración de la 2.0.0).

- Ficha técnica completa (34): placa, BIOS, TPM, procesador, cada módulo de RAM, discos con salud y desgaste, gráficas, pantallas, red, batería y periféricos. Exporta a HTML, JSON y una tabla de Excel.
- Privacidad (15): telemetría, anuncios, apps que se instalan solas, Bing en el menú Inicio, Copilot y Recall, widgets, grabación de juegos y Edge en segundo plano. Guarda cada valor original; la opción 17 lo deshace.
- Seguridad avanzada (85): BitLocker, SMBv1, Escritorio remoto sin NLA, administradores, cuentas sin contraseña y puertos abiertos.
- Pruebas de rendimiento (86), historial de análisis (87) e informes de energía (88).
- Informe nuevo: navegación lateral, medidor por área, gráfica del índice de confiabilidad, filtros, buscador, modo oscuro y botón para PDF.
- La consulta de la licencia de Windows pasó de unos 50 segundos a 2.

## 1.2 y anteriores

- 1.2: Dejar al 100%, 20 herramientas nuevas, menú que vuelve siempre al principal y Ctrl+C que cancela solo la tarea.
- 1.0 y 1.1: primeras versiones (limpieza, velocidad, reparación, informe con puntuación).
