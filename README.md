# MG Toolkit

**Herramientas de Limpieza y Optimización de Windows** · Creado por **Matthew Garay**

MG Toolkit es una herramienta de consola para **Windows 7, 8, 8.1, 10 y 11** que reúne en un solo archivo `.bat` el mantenimiento que hace un técnico de soporte: limpiar, acelerar, reparar Windows, buscar virus, respaldar, instalar programas y revisar el equipo. Al terminar genera un **informe con una puntuación de 0 a 100** que dice qué le falta a Windows para estar al 100% y cómo arreglarlo.

Usa solo herramientas que ya trae Windows (DISM, SFC, CHKDSK, Microsoft Defender, robocopy, pnputil, winget). No instala nada por su cuenta ni toca archivos internos de Windows.

```
  ==================================================================  Matthew Garay
        MG Toolkit  -  Herramientas de Limpieza y Optimizacion de Windows
                       v2.0.0   |   Creado por Matthew Garay
  ==================================================================
   HACER TODO (con informe al final)        RED E INTERNET                            REPARACION
  100  DEJAR AL 100% (arregla, reinicia...)  43  Probar internet (velocidad y fallas)  25  Reparar archivos de Windows
    1  Todo PREGUNTANDO (S/N, T = si a todo) 44  Cambiar DNS (paginas mas rapidas)     26  Revisar errores del disco
    2  Todo AUTOMATICO, sin preguntar        ...                                       ...
    3  Solo revisar y ver el informe
                                             69  Escanear la red (equipos conectados)  73  Reparar el arranque de Windows
   LIMPIEZA                                  70  Ver IP, MAC e IP publica              76  Reparar el audio (sin sonido)
    4  Borrar temporales y basura            ...                                       ...
```

Desde la v1.1 el menú se muestra en **3 columnas** (en ventanas angostas pasa a 2 o 1), **todo vuelve al menú principal** al terminar, **Ctrl+C cancela solo la tarea** en curso y un error inesperado **ya no cierra el programa**.

## Novedades de la v2.2

- **Quitar el antivirus que sobra (opción 92):** con dos antivirus activos el equipo revisa cada archivo dos veces; ahora se ofrece desinstalar el que no es de Microsoft.
- **Limpieza más profunda (opciones 5, 1 y 3):** el Liberador de espacio de Windows en automático borra restos de actualizaciones e instaladores que la limpieza normal no alcanzaba.
- **Diagnóstico más rápido:** Windows Update busca en segundo plano mientras se revisa todo lo demás (unos 14 segundos menos por diagnóstico).

## Novedades de la v2.1

- **Buscar malware escondido (opción 93):** revisa programas de inicio, tareas programadas, servicios y extensiones de Chrome, Edge y Brave, y las políticas con las que el adware secuestra el navegador. Muestra solo lo sospechoso, con el motivo, y desactiva lo que elijas (se deshace con la opción 21).
- **Más rápido:** el menú se dibuja casi al instante (la RAM se lee en 4 ms en vez de 474 ms) y el diagnóstico de las opciones 1 a 4 tarda unos 11 segundos menos.
- El nombre del autor vuelve al encabezado del menú y a los títulos de las ventanas.

## Novedades de la v2.0

- **Numeracion ordenada del 1 al 91.** Cambian los numeros de las opciones: si usas `--opcion N` en scripts, revisa la tabla del MANUAL.md.
- Encabezado del menu rediseñado. Se quito el nombre del autor de la parte superior.
- **Acelerar inteligente** pasa a ser la opción **92** y **Dejar al 100%** la opción **1**.
- Nuevas opciones 51 (salud del disco, SMART) y 52 (temperaturas).

## Novedades de la v1.5

- **Acelerar inteligente (opción 92):** detecta qué frena al equipo (disco mecánico, RAM lenta o en un solo canal, disco lleno, procesador frenado por temperatura, disco al 100 %, antivirus duplicados, telemetría del fabricante), aplica solo lo útil según el hardware (PC vieja, laptop o moderna) y mide el antes y el después, incluido el tiempo de encendido tras reiniciar.
- **Ventana de progreso** en las opciones 1, 3 y 92: muestra el paso actual, la barra y cada acción en vivo, con un botón para cancelar. Al terminar queda abierta con el resultado.
- **Dejar al 100% hace todo el mantenimiento:** además de reparar, limpia navegadores y papelera, cierra procesos innecesarios, aplica los ajustes de velocidad según el hardware y reinicia servicios trabados.
- Los modos automáticos ya no aplican ajustes que no aceleran o perjudican (vaciar la RAM de los programas, apagar apps en segundo plano, CPU al 100 % fijo en laptops).
- Nunca se desactivan los actualizadores de navegadores, Adobe, Java o Zoom: traen parches de seguridad.

## Novedades de la v1.4

- **Interfaz gráfica (`--gui`):** ventana con todas las opciones agrupadas por sección, buscador y botones para ejecutar, simular, ver el manual y abrir los informes.
- **Una opción desde la línea de comandos (`--opcion N`):** ejecuta solo esa herramienta y se detiene al terminar. Se combina con `--dry-run`.
- **Verificación automática:** cada cambio se revisa en GitHub: que el código compile y que todas las opciones estén en el manual.

## Novedades de la v1.3

- **Ficha técnica completa (34):** marca, modelo y características de cada pieza: placa, BIOS, TPM, procesador, cada módulo de RAM, discos con salud y desgaste, gráficas, pantallas, red, batería y periféricos. Se exporta en HTML, JSON y una tabla de Excel con todos los equipos revisados.
- **Privacidad (15):** quita telemetría, anuncios, apps que se instalan solas, Bing en el menú Inicio, Copilot y Recall, widgets, grabación de juegos y Edge en segundo plano. Guarda cada valor original y la opción 17 lo deshace.
- **Seguridad avanzada (85):** BitLocker, SMBv1, Escritorio remoto sin NLA, administradores, cuentas sin contraseña y puertos abiertos con el programa que los abre.
- **Pruebas de rendimiento (86):** CPU, RAM y disco con un índice comparable entre equipos.
- **Historial (87):** cada análisis se guarda y se compara con el anterior.
- **Informes de energía (88):** batería, consumo y estudio de suspensión de Windows.
- **Informe nuevo:** navegación lateral, medidor por área, gráfica del índice de confiabilidad de 30 días, gráfica de la puntuación, filtros y buscador, modo oscuro y botón para PDF.
- La consulta de la licencia de Windows pasó de unos 50 segundos a 2, lo que acelera las opciones 3 y 100.

## Interfaz gráfica

Para usarla, ejecuta el programa con `--gui`, o haz doble clic en `MG Toolkit.bat` y elige la interfaz al abrirlo:

```bat
"MG Toolkit.bat" --gui
```

- **Secciones a la izquierda:** filtra por categoría, o ve todas las opciones juntas.
- **Buscador:** escribe una palabra del nombre de la opción o su número.
- **Ejecutar opción:** abre la herramienta en su propia ventana de consola. Doble clic en una fila hace lo mismo.
- **Ejecutar en simulación:** muestra lo que haría la herramienta sin cambiar nada.
- **Ver manual** y **Abrir informes:** atajos a la documentación y a la carpeta de informes.

![Interfaz gráfica de MG Toolkit](docs/captura-gui.png)

La interfaz usa la misma lista de opciones que el menú de consola, así que siempre están sincronizadas.

## Inicio rápido

1. Descarga `MG Toolkit.bat` y `MANUAL.md` (botón verde **Code** → **Download ZIP**).
2. Haz doble clic en `MG Toolkit.bat` y acepta los permisos de administrador.
3. Escribe el número de una opción y pulsa `ENTER`.

Para ver lo que haría sin cambiar nada, activa el **modo simulación** (opción 39) o ábrelo así:

```bat
"MG Toolkit.bat" --dry-run
```

## Qué incluye

| Área | Herramientas |
|---|---|
| **Hacer todo** | Todo preguntando paso a paso (S / N / T = sí a todo) · Todo automático · Solo diagnóstico con informe |
| **Limpieza** | Temporales y basura · Caché de navegadores · Papelera · Hibernación · Buscar archivos grandes · Quitar apps basura de fábrica · Ver qué ocupa el disco · Buscar archivos duplicados · Caché de Teams y Outlook |
| **Velocidad** | Máximo rendimiento · Liberar RAM · Programas de inicio · Qué consume más · Servicios sin uso · Telemetría, anuncios, Bing, Copilot y widgets · Medir velocidad del disco · Pruebas de rendimiento · Inicio rápido · Deshacer cambios |
| **Actualizar** | Actualizaciones de Windows · Actualizar drivers · Actualizar todos los programas · Instalar programas básicos (Chrome, 7-Zip, VLC, AnyDesk…) · Compatibilidad con Windows 11 · Desinstalar programas |
| **Red e internet** | Probar internet (router, DNS, velocidad) · Cambiar DNS · Programas conectados a internet · Archivo hosts · Quitar proxy de publicidad · Sincronizar la hora · Escanear la red local · IP, MAC e IP pública · Pasar redes WiFi a otro equipo · Unidades de red y carpetas compartidas |
| **Seguridad y respaldo** | Buscar virus con Defender (rápido, completo y sin conexión) · Punto de restauración · Respaldar archivos a USB · Respaldar y restaurar drivers · Cuentas de usuario · Seguridad avanzada (puertos abiertos, SMBv1, Escritorio remoto, administradores) · BitLocker y clave de recuperación · Escritorio remoto · Contraseñas guardadas de Windows · Historial de memorias USB |
| **Reparación** | DISM + SFC · CHKDSK · Optimizar disco · Reparar internet · Reparar Windows Update · Destrabar impresora · Reiniciar servicios · Firewall · Probar RAM · Dispositivos sin driver · Reparar búsqueda · Reparar iconos · Problemas de suspensión · Arranque de Windows · Tienda y sus apps · Office · Audio · Dispositivos fantasma · Perfil temporal de usuario |
| **Información** | Ficha técnica completa (exportable a JSON y Excel) · Historial de análisis · Informes de energía · Batería · Activación de Windows y Office · Contraseñas y reporte de WiFi · Clave de producto · Lista de programas instalados · Historial de fallos y pantallas azules · BIOS y soporte del fabricante · Encendidos y apagados inesperados |
| **Técnico** | Migrar a otro equipo (programas, WiFi, drivers y archivos) · Hoja de servicio para el cliente (HTML para imprimir o PDF) |
| **Sistema** | Mantenimiento semanal programado · Reiniciar en modo seguro o a la BIOS · Atajos a 22 herramientas de Windows |

## Dejar al 100% (opción 100)

Deja Windows sin pendientes, solo:

1. Revisa el equipo y anota la puntuación de inicio.
2. Crea un punto de restauración, limpia, actualiza el antivirus y busca virus, repara Windows (DISM + SFC + CHKDSK) e instala actualizaciones y drivers de Windows Update.
3. Vuelve a revisar y arregla cada pendiente que quede: servicios, firewall, Defender, UAC, modo seguro, espacio, DNS, programas esenciales…
4. Si hace falta, **reinicia solo** y, al iniciar sesión, **continúa donde se quedó** (hasta 5 rondas; cada problema se intenta como máximo 2 veces).

Cada paso muestra una barra de progreso ("Paso 3 de 10") y al final aparece un panel de **antes y después** con colores. Ctrl+C lo cancela; la opción 100 lo retoma después.

## El informe

Al terminar las opciones 1, 2 o 3 se abre un informe HTML (guardado en `Escritorio\MG Toolkit - Informes`) con:

- **Puntuación de 0 a 100** del estado de Windows. Solo cuenta **lo que se puede arreglar con software**: un equipo bien reparado llega a 100.
- **Lo que falta para tener Windows al 100%**, con la solución de cada problema.
- **Notas y sugerencias** aparte, que no bajan la puntuación: hardware (RAM, disco, batería), historial de los últimos 30 días (apagados, pantallas azules) y cosas que necesita revisar el técnico (activación, drivers del fabricante, hosts, proxy).
- **Programas y herramientas que faltan**, con el comando para instalarlos.
- Diagnóstico de Windows, seguridad, hardware, drivers, estabilidad (pantallas azules, errores de disco) e internet.

## Seguridad

- Crea un **punto de restauración** antes de los cambios grandes.
- **Modo simulación** para ver todo sin aplicar nada.
- Solo borra temporales con **más de 1 día**, para no romper programas abiertos.
- Las acciones delicadas (red, firewall, reinicios) **siempre preguntan**.
- No borra una **IP fija** al reparar la red.
- El respaldo de archivos **solo copia**: nunca borra ni mueve.
- Las contraseñas WiFi **no se guardan** en ningún archivo.
- Los cambios de velocidad y de privacidad se deshacen con una opción del menú (17), que restaura el valor original de cada ajuste.

## Requisitos

- Windows 7 SP1, 8, 8.1, 10 u 11 (32 o 64 bits).
- Cuenta de administrador.
- Internet solo para actualizaciones, instalar programas y actualizar el antivirus.

En Windows 7 y 8 el programa se adapta solo: las funciones que esas versiones no tienen se avisan en pantalla, en vez de fallar. El detalle está en el [manual](MANUAL.md#6-windows-7-y-8). Se probó con PowerShell 2.0, el motor que trae Windows 7.

## Documentación

El manual completo, con todas las opciones, qué usar en cada caso y cómo deshacer cambios, está en **[MANUAL.md](MANUAL.md)**.

## Licencia

Distribuido bajo la licencia **MIT**: puedes usarlo, copiarlo, modificarlo y compartirlo libremente, incluso con fines comerciales, siempre que mantengas el aviso de copyright. Se entrega "tal cual", sin garantía. Ver [LICENSE](LICENSE).

## Autor

Creado por **Matthew Garay**.
