# Changelog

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

- Versión anterior. Sin etiqueta de release.