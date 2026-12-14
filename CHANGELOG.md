# Changelog

## 2.4.0

- Opción 93: revisa también dónde se protegen el malware y los intrusos.
  - **Antivirus:** exclusiones de Microsoft Defender (marca en rojo el disco entero, carpetas de usuario, Temp o tipos como .exe) y políticas que lo apagan.
  - **Escondites avanzados:** programas secuestrados (Image File Execution Options y SilentProcessExit), suscripciones WMI, Winlogon (Shell y Userinit) y AppInit_DLLs.
  - **Red:** DNS fijo en servidores desconocidos y proxy automático (PAC).
  - **Control remoto:** AnyDesk, TeamViewer, RustDesk, ScreenConnect, UltraViewer y similares, instalados o sueltos en Descargas o el Escritorio. Avisa si AnyDesk tiene acceso sin vigilancia.
  - **Cuentas:** administradores ocultos, la cuenta Administrador integrada activada y otras cuentas de administrador.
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

- **Numeracion nueva y ordenada:** las opciones van del 1 al 91 en el orden del menu. Antes tenian numeros sueltos (100, 57, 80...).
- **Cambio que rompe compatibilidad:** si usabas --opcion N en scripts o tareas programadas, revisa los numeros con la tabla de MANUAL.md.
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