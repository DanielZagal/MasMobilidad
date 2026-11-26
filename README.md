# +Movilidad

*Navegación peatonal accesible, Offline-First y comunitaria para personas con discapacidad motriz.*

| Campo | Detalle |
| :--- | :--- |
| **Proyecto** | +Movilidad |
| **Equipo** | Equipo Los Doritos |
| **Integrantes** | Sergio Gerardo Cárdenas Mendoza, María Fernanda Vázquez Martínez y Daniel Gustavo Zagal Yescas |
| **Campus** | Coyoacán |
| **Repositorio / Demo** | `[PENDIENTE]` |
| **Licencia** | Apache-2.0 |

---

## 1. Resumen ejecutivo

**+Movilidad** es una aplicación Android *Offline-First* de navegación peatonal accesible para personas con discapacidad motriz, adultos mayores, usuarios con movilidad reducida temporal y peatones sin datos móviles; además, genera diagnósticos confiables para colectivos ciudadanos y autoridades locales[cite: 2]. Su innovación combina cartografía vectorial sin conexión, intercambio comunitario *Peer-to-Peer* por proximidad, una interfaz 100% iconográfica sin barreras de idioma e inteligencia artificial asíncrona con Gemini[cite: 2]. Así, audita barreras arquitectónicas y clasifica rutas seguras en paquetes menores a **15 KB**, operando eficazmente en teléfonos Android de gama baja y media[cite: 2].

---

## 2. Boceto y concepto

### El problema
Las personas con discapacidad motriz enfrentan dos brechas urbanas cotidianas que limitan su autonomía al desplazarse a pie o al conectar con el transporte público[cite: 2]:

* **Invisibilidad de barreras arquitectónicas:** Los navegadores comerciales no registran ni alertan sobre obstáculos peatonales reales como escalones sin rampa, rampas bloqueadas, pavimento roto, banquetas estrechas, obras en curso o elevadores inoperantes[cite: 2].
* **Brecha de conectividad:** Quienes no cuentan con plan de datos móviles o transitan por zonas sin señal (transporte subterráneo, pasos a desnivel y periferias urbanas) quedan excluidos de las soluciones que dependen de conexión permanente a internet[cite: 2].

### Propuesta de solución
**+Movilidad** ofrece un sistema de navegación peatonal diseñado para funcionar primero sin conexión (*Offline-First*) en dispositivos Android estándar de gama baja y media[cite: 2]. La aplicación combina mapas vectoriales locales ligeros, reportes ciudadanos mediante íconos y fotos comprimidas, intercambio directo de alertas entre teléfonos cercanos sin usar datos móviles y validación inteligente en la nube cuando existe conexión disponible[cite: 2].

* **Bocetos / Wireframes de interfaz:** `[PENDIENTE: Agregar imágenes o enlace a los bocetos de pantallas]`[cite: 2]
* **Flujo de navegación iconográfica:** `[PENDIENTE: Agregar tabla de pictogramas estandarizados]`[cite: 2]

### Público objetivo
* **Usuarios primarios:** Personas usuarias de silla de ruedas (manual o eléctrica), personas usuarias de muletas, bastones de apoyo o andaderas, adultos mayores, personas con movilidad reducida temporal, peatones en periferias urbanas y usuarios sin datos móviles[cite: 2].
* **Beneficiarios secundarios:** Colectivos ciudadanos y autoridades locales que necesitan diagnósticos confiables y georreferenciados sobre el estado real de rampas, banquetas y elevadores[cite: 2].

### Alineación con los Objetivos de Desarrollo Sostenible (ODS)

| ODS | Metas | Aporte directo de +Movilidad |
| :--- | :--- | :--- |
| **ODS 10: Reducción de las desigualdades** | 10.2 y 10.3 | Garantiza inclusión física, económica y comunicativa sin exigir saldo celular ni un idioma común (arquitectura *Offline-First* + P2P + interfaz 100% iconográfica). Reduce desvíos forzados, riesgos viales y tiempos de traslado. |
| **ODS 11: Ciudades y comunidades sostenibles** | 11.2, 11.3 y 11.7 | Resuelve la accesibilidad peatonal de primera y última milla hacia el transporte público, convierte aceras y cruces en espacios transitables y autónomos, y construye un inventario ciudadano georreferenciado y auditado por IA para priorizar el mantenimiento urbano. |[cite: 2]

---

## 3. Documentación funcional

La aplicación integra cinco funcionalidades centrales diseñadas para operar con autonomía local y actualización comunitaria[cite: 2]:

1. **Registro offline en campo:** Captura trazas peatonales (GPS/GNSS), tiempos de recorrido, reportes rápidos mediante pictogramas y evidencia fotográfica comprimida en formato WebP de barreras arquitectónicas, todo sin requerir conexión a internet[cite: 2].
2. **Cartografía vectorial 100% offline:** Despliega mapas vectoriales ligeros almacenados en el dispositivo, enfocados en la red peatonal accesible y en las estaciones de transporte público[cite: 2].
3. **Propagación comunitaria Peer-to-Peer (P2P):** Intercambia paquetes locales de alertas entre dispositivos cercanos sin internet ni datos móviles, manteniendo actualizada la información del entorno entre usuarios[cite: 2].
4. **Evaluación y categorización inteligente de rutas:** Clasifica los tramos peatonales según el perfil motriz del usuario mediante sincronización asíncrona con la nube[cite: 2].
5. **Navegación y alertas 100% iconográficas:** Guía al peatón únicamente mediante pictogramas universales estandarizados de alto contraste, flechas direccionales y alertas de proximidad, eliminando textos extensos, soporte multilenguaje y guías de audio[cite: 2].

### Categorías de accesibilidad de rutas

| Categoría | Indicador visual | Significado y comportamiento del sistema |
| :--- | :--- | :--- |
| **Categoría A** | Verde | Ruta óptima y accesible para el perfil motriz del usuario. |
| **Categoría B** | Amarillo | Ruta transitable con precaución; presenta condiciones parciales que requieren atención. |
| **Categoría C** | Rojo | Ruta no recomendada o bloqueada; el sistema degrada el tramo obstruido y promueve la mejor ruta alterna. |[cite: 2]

---

## 4. Documentación técnica

### Arquitectura general
**+Movilidad** emplea una arquitectura **Offline-First con procesamiento híbrido asíncrono en la nube e intercambio P2P local**[cite: 2]. El dispositivo móvil ejecuta de forma autónoma el almacenamiento, el renderizado del mapa, la captura de evidencia y la propagación por proximidad; el análisis intensivo con inteligencia artificial se delega a la nube únicamente cuando el teléfono recupera conexión a Wi-Fi o red móvil, evitando sobrecargar dispositivos económicos[cite: 2].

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
```[cite: 2]

### Stack tecnológico

| Capa / Componente | Tecnología | Función en el proyecto |
| :--- | :--- | :--- |
| **Plataforma objetivo** | Android (gama baja y media) | Ejecución fluida y accesible en teléfonos estándar de bajo costo. |
| **Lenguaje y SDK mínimo** | Dart | Lenguaje de programación para apps móviles. |
| **Base de datos local** | SQLite / Room | Almacenamiento offline de trazas, reportes, evidencia y paquetes de rutas. |
| **Cartografía offline** | MapLibre Native + PMTiles | Renderizado de mapas vectoriales ligeros de red peatonal y transporte público sin conexión. |
| **Comunicación P2P** | Google Nearby Connections API | Intercambio directo de alertas locales vía Bluetooth y Wi-Fi Direct sin datos móviles. |
| **Compresión multimedia** | WebP | Compresión ligera de fotografías de barreras arquitectónicas. |
| **Formato de intercambio** | JSON ultracompacto (< 15 KB) | Empaquetado estricto de rutas, distancias, maniobras y códigos de pictogramas. |
| **Inteligencia Artificial** | API de Gemini (Gemini 2.5 Flash) | Auditoría visual, validación de reportes y categorización de rutas en la nube. |
| **Backend / Servidor intermedio** | `[PENDIENTE]` | `[PENDIENTE]` |[cite: 2]

### Integración de Gemini en el flujo de la aplicación
La integración de **Gemini 2.5 Flash** ocurre mediante una arquitectura híbrida **asíncrona en la nube** durante la sincronización (cuando el dispositivo cuenta con Wi-Fi o red móvil), manteniendo bajo el consumo de memoria y batería en el teléfono[cite: 2].

**Insumos enviados a Gemini:**
1. **Trazas GNSS y telemetría:** Recorridos peatonales que permiten detectar patrones como detenciones bruscas o retornos inesperados[cite: 2].
2. **Evidencia fotográfica:** Imágenes de las barreras comprimidas en formato WebP[cite: 2].
3. **Reportes y validaciones por íconos:** Etiquetas iconográficas registradas por la comunidad[cite: 2].
4. **Perfil motriz del usuario:** Tipo de apoyo o movilidad del peatón para personalizar la evaluación[cite: 2].

**Tareas ejecutadas por Gemini:**
1. **Interpretación visual:** Identifica el tipo de barrera arquitectónica en la imagen, estima el ancho libre en metros, detecta desniveles o pendientes y descarta reportes falsos[cite: 2].
2. **Categorización de rutas:** Evalúa cada tramo y lo clasifica en Categoría A (Verde / Óptima), Categoría B (Amarillo / Transitable con precaución) o Categoría C (Rojo / No recomendada o bloqueada), degradando los tramos obstruidos y promoviendo la mejor ruta alterna[cite: 2].
3. **Salida estructurada ligera (< 15 KB):** Devuelve un JSON estricto con códigos de pictogramas, distancias y maniobras (sin textos extensos dependientes de idioma), listo para guardarse en SQLite/Room y propagarse vía P2P[cite: 2]
