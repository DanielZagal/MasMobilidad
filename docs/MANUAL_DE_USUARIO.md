# Manual de Usuario: +Movilidad

> **Versión documentada:** `v0.4.0`  
> **¿Para quién es esta guía?** Para cualquier persona que use **+Movilidad** por primera vez. No necesitas conocimientos técnicos ni tener saldo o datos móviles mientras caminas.

---

## 1. ¿Qué es +Movilidad?

**+Movilidad** es una aplicación para teléfonos Android que te ayuda a moverte a pie de forma más segura y autónoma cuando usas silla de ruedas, muletas, bastón, andadera o tienes movilidad reducida.

* **Funciona sin internet:** puedes ver el mapa, consultar alertas y reportar obstáculos aunque no tengas datos móviles ni señal.
* **Sin textos largos ni audio:** toda la información se muestra con **íconos grandes, colores de alto contraste, formas distintas y números cortos** (por ejemplo `1.2m` o `94%`).
* **Ayuda entre peatones:** cuando te cruzas cerca de otra persona que también usa la app, ambos teléfonos pueden compartir alertas sin gastar saldo.

---

## 2. Antes de empezar

### Requisitos del teléfono
* Teléfono **Android 7.0 o superior** (funciona en modelos económicos de gama baja y media).
* **Descarga e instalación:** `[PENDIENTE: Agregar enlace de descarga del archivo APK o tienda de aplicaciones e instrucciones finales de instalación]`.
  * *(Nota de fase actual: mientras se publica el instalador final, la app se instala por cable USB en modo de pruebas desde una computadora con Flutter).*

### Permisos que solicita la aplicación
Al abrir la app por primera vez, el teléfono te pedirá algunos permisos para funcionar correctamente:

1. **Ubicación (GPS):** sirve para saber en qué calle estás, centrar el mapa en tu posición y detectar obstáculos durante tus recorridos.
2. **Bluetooth y Wi-Fi cercano (Dispositivos cercanos):** sirve para enviar y recibir alertas con otros usuarios cercanos **sin usar internet ni datos móviles**.
3. **Cámara:** `[PENDIENTE: Se solicitará en la versión v0.5.0 cuando se active la cámara en vivo; actualmente la app incluye una imagen de muestra para pruebas]`.

### Mapa de tu zona
* Si ya descargaste o guardaste un mapa local en tu teléfono, la app lo abrirá automáticamente sin internet.
* Si aún no hay un mapa guardado en el teléfono, la primera vez que abras la app con Wi-Fi cargará el mapa base en línea. `[PENDIENTE: Indicar pasos del gestor de descarga de mapas por zona dentro de la app cuando se integre]`.

---

## 3. Conoce la pantalla principal

Cuando termina de cargar (verás un ícono de mapa y un círculo girando), aparecerá el mapa con controles flotantes en las esquinas y en la parte inferior:

| Zona de la pantalla | Ícono(s) que verás | ¿Para qué sirve? |
| :--- | :--- | :--- |
| **Arriba a la izquierda** | Nube (`ONLINE`) o Pin (`OFFLINE`) + **Ícono de tu perfil** | Muestra si el mapa está usando un archivo guardado en el teléfono o internet, y te deja cambiar tu **perfil de movilidad**. |
| **Arriba a la derecha** | Ícono de **contraste** | Cambia la **paleta de colores** para personas con daltonismo o visión en escala de grises. |
| **Arriba al centro** | **Barra con insignia de categoría**, `%`, `KB` y alertas | Muestra qué tan accesible es la ruta actual, sus ventajas (como rampas) y la alerta más cercana. Si la tocas, abre la lista completa de reportes. |
| **Abajo a la derecha** | Botones **`+`**, **`-`** y **mira de ubicación** | Acerca el mapa (`+`), aléjalo (`-`) o vuelve a centrar la vista donde estás tú. |
| **Abajo (barra de 5 botones)** | Campana `+`, círculo rojo/stop, señal Wi-Fi/P2P, nube con flechas, ajustes | Permite **reportar un obstáculo**, **grabar tu recorrido**, **activar el intercambio P2P sin internet**, **sincronizar con Wi-Fi/datos** y **ver el panel de estado**. |

---

## 4. Guía paso a paso

### Paso 1: Elige tu perfil de movilidad y tus colores

1. Toca el botón de **perfil** en la esquina superior izquierda hasta ver el ícono que representa cómo te desplazas:
   * **Silla de ruedas manual**
   * **Silla de ruedas eléctrica**
   * **Muletas, bastón o andadera**
   * **Adulto mayor o movilidad reducida temporal**
2. Si necesitas adaptar los colores por daltonismo o alto contraste, toca el botón de **contraste** en la esquina superior derecha para alternar entre los 4 modos visuales:
   * **Universal / Rojo-Verde (Protanopía y Deuteranopía):** Azul (óptimo), Amarillo/Ámbar (precaución), Magenta oscuro (bloqueado).
   * **Azul-Amarillo (Tritanopía):** Turquesa (óptimo), Coral rojizo (precaución), Borgoña (bloqueado).
   * **Escala de grises (Acromatopsia):** Tonos de gris/negro/blanco con bordes más gruesos y líneas discontinuas.

> **Importante:** Además del color, cada nivel de accesibilidad tiene su propia **forma**:
> * **Círculo** = Ruta o punto **Óptimo (Categoría A)**.
> * **Cuadrado con esquinas redondeadas** = **Precaución (Categoría B)**.
> * **Octágono (esquinas recortadas)** = **Bloqueado / No recomendado (Categoría C)**.

---

### Paso 2: Explora el mapa y revisa alertas de tu ruta

1. Usa tus dedos o los botones **`+`** y **`-`** para acercar o alejar el mapa.
2. Toca el botón de **mira de ubicación** (abajo a la derecha) para centrar el mapa en tu posición actual.
3. En el mapa verás puntos de colores que marcan los obstáculos reportados.
4. Toca la **barra superior central** para abrir la lista de obstáculos de la ruta:
   * Verás el ícono del problema, el ancho libre (`m`), la pendiente (`%`), la altura de escalón (`cm`) y cuántas personas lo han confirmado.
   * Si estás en el lugar y ves que el obstáculo es real, toca el botón de **pulgar arriba** para sumar `+1` confirmación comunitaria.

> **Nota sobre rutas:** En la versión actual `v0.4.0` la pantalla muestra la ruta enfocada por defecto y sus alertas; `[PENDIENTE: Agregar en versión futura la selección libre de destino en el mapa y el guiado paso a paso entre múltiples rutas alternas]`.

---

### Paso 3: Reporta un obstáculo en la calle (sin internet)

Si encuentras una barrera que dificulta o impide el paso:

1. Toca el **primer botón de la barra inferior** (ícono de campana con `+`).
2. Selecciona el **ícono del problema** que encontraste:
   * Banqueta estrecha
   * Escalón sin rampa
   * Banqueta cerrada
   * Elevador fuera de servicio
   * Pendiente pronunciada
   * Pavimento dañado
   * Obstáculo temporal
3. Elige el **nivel de gravedad** (Óptimo, Precaución o Bloqueado).
4. Ajusta con **`-`** y **`+`** los datos aproximados que ves en el lugar:
   * **Ancho libre** disponible en metros (`m`).
   * **Pendiente** aproximada (`%`).
   * **Altura de escalón** (`cm`).
5. *(Opcional)* Toca el ícono de **cámara** para adjuntar evidencia.
   * *(Nota: en `v0.4.0` este botón adjunta una imagen de prueba para validar el sistema; en `v0.5.0` abrirá la cámara real del teléfono).*
6. Toca el botón verde/principal con la **palomita** para guardar. El reporte quedará guardado en tu teléfono aunque no tengas señal.

---

### Paso 4: Graba tu recorrido para detectar obstáculos automáticamente

1. Toca el **segundo botón de la barra inferior** (círculo rojo de grabación) antes de iniciar tu camino.
2. Mientras avanzas, la app registra tu movimiento de forma privada en tu teléfono y detecta si tuviste que detenerte de golpe o dar media vuelta por un obstáculo inesperado.
3. Al terminar, vuelve a tocar el botón (**cuadrado/stop**) para guardar el recorrido en tu teléfono.

---

### Paso 5: Comparte y recibe alertas sin gastar datos (P2P)

1. Asegúrate de tener encendidos el **Bluetooth** y el **Wi-Fi** del teléfono (no necesitas estar conectado a una red ni tener saldo).
2. Toca el **tercer botón de la barra inferior** (ícono de antena/señal). Cuando quede encendido en color resaltado, tu teléfono estará buscando y compartiendo alertas ligeras con otros usuarios cercanos de **+Movilidad**.
3. Para apagarlo y ahorrar batería, vuelve a tocar el mismo botón.

---

### Paso 6: Sincroniza tus reportes cuando tengas Wi-Fi o datos

1. Cuando regreses a un lugar con internet (`Wi-Fi` o datos móviles), fíjate en el **cuarto botón de la barra inferior** (nube con flechas). Si tiene un circulito con un número, indica cuántos reportes o recorridos están pendientes de enviarse.
2. Toca ese botón para que la aplicación envíe los reportes pendientes, actualice la evaluación de las rutas y los deje listos para compartir.

---

### Paso 7: Consulta el panel de estado

Si tocas el **quinto botón de la barra inferior** (ícono de ajustes/controles), verás un resumen numérico con íconos:
* Rutas guardadas en tu teléfono.
* Reportes visibles en la ruta actual.
* Reportes pendientes por sincronizar.
* Recorridos GPS pendientes por sincronizar.
* Dispositivos cercanos conectados en P2P, paquetes enviados, recibidos y rechazados.
* **Modo de análisis:** un ícono de **estrellas** indica conexión configurada con la IA de Gemini en la nube; un ícono de **chip** indica que está operando en modo local offline sin clave de API.
* **Estado del mapa:** pin offline (archivo guardado en el teléfono) o nube (mapa en línea).

*(En la parte inferior de este panel existen dos botones adicionales para pruebas de campo: simular un recorrido con obstáculo y forzar el envío P2P de la ruta actual).*

---

## 5. Solución rápida de problemas

| Situación | Qué hacer |
| :--- | :--- |
| **Aparece una pantalla de error con un ícono de recarga al abrir la app** | Toca el botón con la flecha circular para reintentar el inicio. |
| **El mapa no me ubica donde estoy** | Verifica que el **GPS / Ubicación** del teléfono esté encendido y hayas aceptado el permiso de ubicación; luego toca el botón de **mira** (abajo a la derecha). |
| **El intercambio P2P no encuentra a nadie cercano** | Confirma que ambos teléfonos tengan encendido **Bluetooth**, **Wi-Fi** y los permisos de **Dispositivos cercanos**, y que ambos hayan tocado el botón de señal P2P. |
| **Los colores del mapa o alertas se confunden** | Toca el botón de **contraste** (arriba a la derecha) para cambiar al modo de daltonismo o alto contraste en escala de grises que te resulte más claro. |
| **No tengo internet al guardar un reporte** | No pasa nada: el reporte se guarda en tu teléfono y el contador de la nube te recordará enviarlo cuando vuelvas a tener Wi-Fi o datos. |
