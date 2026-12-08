# Laboratorio SpeedRunners

David Francisco Lovos Argueta · Gestión de Servidores Web · UNIVO

Al inicio había dos backends, cada uno con una espera de 500 ms. Cada vez que alguien pedía la lista de entregas, el servidor volvía a prepararla. Bajé la espera a 50 ms, agregué dos backends y configuré Nginx para mandar cada consulta al que tuviera menos conexiones activas. También activé gzip para reducir el tamaño de las respuestas y guardé la lista en caché por 30 segundos para poder reutilizarla.

En cada prueba envié 1,000 solicitudes con 100 al mismo tiempo. Con curl, el promedio de diez consultas bajó de 5.40 a 3.42 ms. Bajo carga pasó algo distinto: ApacheBench registró 24.637 ms por solicitud en la prueba base y 27.726 ms en la optimizada. También pasó de atender unas 4,059 solicitudes por segundo a unas 3,607. En esa corrida mejoró el tiempo con curl, pero no el rendimiento bajo carga.

ApacheBench registró cero solicitudes fallidas y cero respuestas fuera del rango 2xx en ambas pruebas. El script mostró 100 % de error en la base porque no contó ninguna respuesta 2xx en los registros de Nginx para esa prueba. Ese dato contradice el resultado del cliente y queda sin confirmar. En la versión optimizada, ambos registros coincidieron: hubo 0 % de errores y el promedio quedó por debajo de la meta de 500 ms.

En el dashboard se ven 1,010 aciertos y 3 fallos de caché. Nginx respondió desde la caché en el 99.7 % de esas consultas. Las que llegaron a los backends se repartieron entre los cuatro servidores.

![Dashboard de SpeedRunners con latencia, caché, conexiones, CPU y memoria](evidencias/01-dashboard.png)

Con cAdvisor revisé cómo cambió el uso de CPU durante el monitoreo.

![Gráficas de uso de CPU en cAdvisor](evidencias/02-cadvisor.png)

Aprendí que una consulta rápida no basta para saber cómo responde el sistema cuando llegan muchas al mismo tiempo. Para probar con 100,000 usuarios, aumentaría la carga poco a poco desde varias máquinas y revisaría la latencia, los errores y el consumo de recursos en cada paso.
