# MercadosYA 3.0 · Fase 1
Rama separada de la aplicación móvil 2.2. No hay conexión a una base remota ni cobros.
- admin.html: panel de superadministración de demostración, sin autenticación, datos locales no compartidos.
- mobile-preview.html: marco móvil para revisar la app desde PC.
- database/initial_schema.sql: borrador de esquema PostgreSQL para un nuevo proyecto Supabase. No ejecutar sobre HumanHub ni sobre una base existente.
## Activación real
1. Confirmar organización y costo del proyecto independiente.
2. Crear el proyecto y aplicar el esquema, revisar políticas con usuarios de prueba y ejecutar asesores de seguridad.
3. Configurar Auth y asignar superadmin mediante app_metadata desde un entorno de confianza. No dar roles por user_metadata.
4. Conectar panel y aplicación con clave publicable, nunca service_role. Migrar datos reales después de validación.
5. Verificar plano y puntos QR en sitio antes de publicar. La ruta debe tener nodos y conexiones verificadas.
6. Validar permisos cruzados, privacidad, persistencia, PWA y piloto.
Tarifa de referencia: USD 10 por comercio/año. Los registros de pago serán manuales en fase inicial; no se procesarán pagos en este prototipo.