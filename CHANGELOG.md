# Changelog

## Sin publicar

- **Diagnostico de rendimiento en vivo** (opciones 1, 2 y 3): mide unos 4 segundos la paginacion de memoria y la carga del disco, y dice que proceso tiene mas actividad de archivos.
- **Uso de RAM por aplicacion:** avisa si navegadores y VS Code consumen mas del 40 % de la RAM, y lista los 4 programas que mas usan.
- **Equipos de 8 GB:** el limite de programas al inicio baja de 10 a 6, y la RAM de 8 GB se marca como nota (16 GB es la mejora mas notoria).
- **SysMain y efectos visuales:** se marcan como sugerencia cuando conviene cambiarlos. Son notas: no bajan la puntuacion.
- **Opcion 14 ahora es "Acelerar el equipo":** además de máximo rendimiento, pone el ahorro de memoria de Edge y Chrome (las pestañas inactivas dejan de ocupar RAM), evita que Chrome siga corriendo al cerrarlo, y en SSD apaga SysMain y activa TRIM. Todo se guarda y la opción 21 lo deshace.

- **Nuevas opciones 92 a 95** (grupo "Acelerar y diagnosticar"): disco al 100 % segundo a segundo con veredicto y reporte (92), quitar del inicio el software de relleno con confirmacion y deshacer (93), extensiones de Chrome, Edge y VS Code con su RAM (94), y analisis de Defender fuera de horario sin excluir carpetas (95).
- **Opcion 14 mide antes y despues** con la prueba de rendimiento de la opcion 22, y en HDD pasa la busqueda de Windows a manual. Tambien desactiva la entrega de actualizaciones entre PCs.
- **Opcion 21 deshace tambien** el inicio, Defender y la busqueda.
- **Informe rediseñado:** "Que hacer primero" con las 6 prioridades, graficas del disco, antes y despues de la opcion 14, extensiones, y mejor jerarquia visual.
- **Correcciones:** el informe citaba opciones con la numeracion vieja (22 y 63 en vez de 86 y 88).

## 2.0.0

- **Numeracion nueva y ordenada:** las opciones van del 1 al 89 en el orden del menu. Antes tenian numeros sueltos (100, 57, 80...).
- **Cambio que rompe compatibilidad:** si usabas --opcion N en scripts o tareas programadas, revisa los numeros con la tabla de MANUAL.md.
- Menu: linea de ayuda para quien no sabe por donde empezar ("escribe 1").
- Encabezado del menu rediseÃ±ado como recuadro. Se quito el nombre del autor de la parte superior y del titulo de la ventana.
- Nueva opcion 51: salud del disco (SMART), con desgaste, errores y temperatura de cada disco.
- Nueva opcion 52: temperaturas de procesador, grafica y discos, cuando el equipo las informa a Windows.
- Manual, README y mensajes del programa actualizados a la nueva numeracion.
## 1.4.0

- Nueva interfaz gráfica ("MG Toolkit.bat" --gui): secciones, buscador, tabla de opciones y botones para ejecutar, simular, ver el manual y abrir los informes.
- Nuevo argumento --opcion N: ejecuta una sola opción y sale al terminar. Se combina con --dry-run.
- La lista de opciones se movió a Get-MenuSecciones, única fuente para el menú de consola y la interfaz gráfica.
- Corrección: la lista de opciones de la interfaz se mostraba como una sola fila combinada.
- Verificación automática en GitHub (sintaxis PowerShell y cobertura del manual).

## 1.3

- Versión anterior. Sin etiqueta de release.