# Changelog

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