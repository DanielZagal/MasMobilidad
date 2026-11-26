# +Movilidad

*Navegación peatonal accesible, Offline-First y comunitaria para personas con discapacidad motriz.*

| Campo | Detalle |
| :--- | :--- |
| **Proyecto** | +Movilidad |
| **Equipo** | Equipo Los Doritos |
| **Integrantes** | Sergio Gerardo Cárdenas Mendoza, María Fernanda Vázquez Martínez y Daniel Gustavo Zagal Yescas |
| **Campus** | Coyoacán |
| **Licencia** | Apache-2.0 |

---

## 1. Resumen ejecutivo

**+Movilidad** es una aplicación Android *Offline-First* de navegación peatonal accesible para personas con discapacidad motriz, adultos mayores, usuarios con movilidad reducida temporal y peatones sin datos móviles; además, genera diagnósticos confiables para colectivos ciudadanos y autoridades locales. Su innovación combina cartografía vectorial sin conexión, intercambio comunitario *Peer-to-Peer* por proximidad, una interfaz 100% iconográfica sin barreras de idioma e inteligencia artificial asíncrona con Gemini. Así, audita barreras arquitectónicas y clasifica rutas seguras en paquetes menores a **15 KB**, operando eficazmente en teléfonos Android de gama baja y media.

---

## 2. Boceto y concepto

### El problema
Las personas con discapacidad motriz enfrentan dos brechas urbanas cotidianas que limitan su autonomía al desplazarse a pie o al conectar con el transporte público:

* **Invisibilidad de barreras arquitectónicas:** Los navegadores comerciales no registran ni alertan sobre obstáculos peatonales reales como escalones sin rampa, rampas bloqueadas, pavimento roto, banquetas estrechas, obras en curso o elevadores inoperantes.
* **Brecha de conectividad:** Quienes no cuentan con plan de datos móviles o transitan por zonas sin señal (transporte subterráneo, pasos a desnivel y periferias urbanas) quedan excluidos de las soluciones que dependen de conexión permanente a internet.

### Propuesta de solución
**+Movilidad** ofrece un sistema de navegación peatonal diseñado para funcionar primero sin conexión (*Offline-First*) en dispositivos Android estándar de gama baja y media. La aplicación combina mapas vectoriales locales ligeros, reportes ciudadanos mediante íconos y fotos comprimidas, intercambio directo de alertas entre teléfonos cercanos sin usar datos móviles y validación inteligente en la nube cuando existe conexión disponible.

### Público objetivo
* **Usuarios primarios:** Personas usuarias de silla de ruedas (manual o eléctrica), personas usuarias de muletas, bastones de apoyo o andaderas, adultos mayores, personas con movilidad reducida temporal, peatones en periferias urbanas y usuarios sin datos móviles.
* **Beneficiarios secundarios:** Colectivos ciudadanos y autoridades locales que necesitan diagnósticos confiables y georreferenciados sobre el estado real de rampas, banquetas y elevadores.

### Alineación con los Objetivos de Desarrollo Sostenible (ODS)

| ODS | Metas | Aporte directo de +Movilidad |
| :--- | :--- | :--- |
| **ODS 10: Reducción de las desigualdades** | 10.2 y 10.3 | Garantiza inclusión física, económica y comunicativa sin exigir saldo celular ni un idioma común (arquitectura *Offline-First* + P2P + interfaz 100% iconográfica). Reduce desvíos forzados, riesgos viales y tiempos de traslado. |
| **ODS 11: Ciudades y comunidades sostenibles** | 11.2, 11.3 y 11.7 | Resuelve la accesibilidad peatonal de primera y última milla hacia el transporte público, convierte aceras y cruces en espacios transitables y autónomos, y construye un inventario ciudadano georreferenciado y auditado por IA para priorizar el mantenimiento urbano. |

---

## 3. Documentación funcional

La aplicación integra cinco funcionalidades centrales diseñadas para operar con autonomía local y actualización comunitaria:

1. **Registro offline en campo:** Captura trazas peatonales (GPS/GNSS), tiempos de recorrido, reportes rápidos mediante pictogramas y evidencia fotográfica comprimida en formato WebP de barreras arquitectónicas, todo sin requerir conexión a internet.
2. **Cartografía vectorial 100% offline:** Despliega mapas vectoriales ligeros almacenados en el dispositivo, enfocados en la red peatonal accesible y en las estaciones de transporte público.
3. **Propagación comunitaria Peer-to-Peer (P2P):** Intercambia paquetes locales de alertas entre dispositivos cercanos sin internet ni datos móviles, manteniendo actualizada la información del entorno entre usuarios.
4. **Evaluación y categorización inteligente de rutas:** Clasifica los tramos peatonales según el perfil motriz del usuario mediante sincronización asíncrona con la nube.
5. **Navegación y alertas 100% iconográficas:** Guía al peatón únicamente mediante pictogramas universales estandarizados de alto contraste, flechas direccionales y alertas de proximidad, eliminando textos extensos, soporte multilenguaje y guías de audio.

### Categorías de accesibilidad de rutas

| Categoría | Indicador visual | Significado y comportamiento del sistema |
| :--- | :--- | :--- |
| **Categoría A** | Verde | Ruta óptima y accesible para el perfil motriz del usuario. |
| **Categoría B** | Amarillo | Ruta transitable con precaución; presenta condiciones parciales que requieren atención. |
| **Categoría C** | Rojo | Ruta no recomendada o bloqueada; el sistema degrada el tramo obstruido y promueve la mejor ruta alterna. |

---

## 4. Documentación técnica

### Arquitectura general
**+Movilidad** emplea una arquitectura **Offline-First con procesamiento híbrido asíncrono en la nube e intercambio P2P local**. El dispositivo móvil ejecuta de forma autónoma el almacenamiento, el renderizado del mapa, la captura de evidencia y la propagación por proximidad; el análisis intensivo con inteligencia artificial se delega a la nube únicamente cuando el teléfono recupera conexión a Wi-Fi o red móvil, evitando sobrecargar dispositivos económicos.

```text
+-------------------------------------------------------------------+
|                   DISPOSITIVO ANDROID (OFFLINE)                   |
|                                                                   |
|  [Interfaz 100% Iconográfica] <---> [MapLibre Native + PMTiles]   |
|               |                                                   |
|               v                                                   |
|    [Captura en campo: GNSS + Pictogramas + Fotos WebP]            |
|               |                                                   |
|               v                                                   |
|       [Base de Datos Local: SQLite / Room]                        |
|          |                             ^                          |
+----------|-----------------------------|--------------------------+
           |                             |
           | (Sin internet)              | (Con Wi-Fi o datos móviles)
           v                             v
+--------------------------+   +------------------------------------+
| PROPAGACIÓN LOCAL P2P    |   | SINCRONIZACIÓN ASÍNCRONA EN NUBE   |
| Google Nearby Connections|   | API de Gemini (Gemini 2.5 Flash)   |
| (Bluetooth/Wi-Fi Direct) |   |                                    |
|                          |   | 1. Interpretación visual (WebP)    |
| Intercambio de paquetes  |   | 2. Categorización de rutas (A/B/C) |
| JSON (< 15 KB) entre     |   | 3. Salida JSON estricta (< 15 KB)  |
| dispositivos cercanos    |   +------------------------------------+
+--------------------------+
