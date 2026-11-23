# Diseño: "Dejar al 100%", calificación separada y pantallas nuevas (v1.2)

## Para qué
Que MG Toolkit deje el equipo en 100/100 sin pendientes que el programa pueda resolver, y que lo que no
depende del software (hardware, historial, licencias, drivers del fabricante) no impida llegar a 100.

## Lo que pidió el usuario
1. **Dejar al 100%**: diagnostica, arregla todo lo arreglable, reinicia solo y continúa después del reinicio.
   Repite hasta que no quede nada por arreglar.
2. **Calificación separada**: la puntuación 0-100 cuenta solo lo arreglable; hardware e historial van como notas.
3. **Pantallas nuevas**: barra de progreso "Paso 3 de 12", panel antes/después con colores, resumen final claro.

## Decisiones tomadas por Claude (corregibles)
- La opción se llama **100** en el menú ("DEJAR AL 100%"), en la sección HACER TODO.
- Cada revisión del diagnóstico tiene un **tipo**: `Arreglable` o `Nota`. Son notas: versión de Windows,
  compatibilidad con Windows 11, activación, virus que Defender no pudo quitar, archivo hosts y proxy
  (requieren revisión humana), RAM, discos, SSD, temperatura, batería, driver de video, BIOS, pantallas
  azules, apagados inesperados, errores de disco y WHEA del historial, programas que se cierran solos,
  programas al inicio (decisión del usuario), sin conexión a internet y winget ausente.
- Puntuación = 100 − 12 × críticos − 4 × atenciones, **solo sobre los arreglables**.
- Reanudar tras reiniciar: tarea programada "al iniciar sesión" del mismo usuario, con privilegios altos,
  que abre `MG Toolkit.bat --continuar-100`. El estado se guarda en `ProgramData\MGToolkit\fix100.xml`.
  La tarea se borra al reanudar y al terminar. Al reanudar hay 15 s para cancelar con la tecla C.
- Límites para no entrar en bucle: máximo 5 rondas, y cada problema se intenta como máximo 2 veces.
  Si una ronda no logra nada nuevo, termina y lista lo que requiere al técnico.
- Ronda 1: punto de restauración, limpieza (sin vaciar la papelera salvo poco espacio), firmas y análisis
  rápido de Defender, drivers de Windows Update, DISM + SFC. Luego diagnostica y aplica arreglos dirigidos.
- En modo simulación hace una sola ronda y no reinicia.
- Pantallas en ASCII + bloques (█ ░) generados en tiempo de ejecución para mantener el .bat en ASCII.

## No objetivos
- No instala drivers de páginas de fabricantes ni actualizaciones de versión de Windows.
- No borra entradas de hosts ni proxies sin que el técnico lo revise.
- No desactiva programas de inicio por su cuenta.
