/// Textos legales de Spectrum. Si cambias el contenido de forma importante,
/// sube [version]: a todas las personas se les volverá a pedir aceptar.
class LegalTexts {
  LegalTexts._();

  static const int version = 2;

  static const privacyTitle = 'Aviso de privacidad';
  static const dataTitle = 'Tratamiento de datos y términos de uso';

  static const List<LegalSection> privacy = [
    LegalSection('Responsable del tratamiento',
        'Spectrum es responsable del tratamiento de los datos personales que nos proporcionas al crear y usar tu cuenta, '
            'conforme a la Ley Federal de Protección de Datos Personales en Posesión de los Particulares y demás normas aplicables. '
            'Este aviso te explica qué datos recopilamos, para qué los usamos, con quién los compartimos y cómo puedes ejercer tus derechos.'),
    LegalSection('Datos personales que recopilamos',
        '• Datos de cuenta: nombre completo, correo electrónico, fecha de nacimiento y contraseña. La contraseña nunca se guarda en texto legible: el servicio de autenticación la almacena cifrada.\n'
            '• Datos de perfil: nombre de usuario, foto, descripción, ciudad, país o región, géneros, artistas y canciones favoritas, y nivel de dificultad de los juegos.\n'
            '• Datos de tu música: si conectas tu cuenta de ListenBrainz, las canciones que escuchas, lo que suena en este momento, y tus artistas y canciones más escuchados.\n'
            '• Datos de uso: solicitudes de amistad, conexiones, mensajes y fotos que envías en los chats, partidas, puntos, monedas, rangos y compras de la tienda.\n'
            '• Datos de seguridad: si activas la verificación en dos pasos, el servidor guarda el factor de autenticación asociado a tu cuenta.\n'
            '• Datos técnicos mínimos: identificadores de sesión y registros necesarios para que la app funcione y para prevenir abusos.\n'
            'No recopilamos datos personales sensibles (salud, origen étnico, creencias, orientación sexual, datos financieros o biométricos).'),
    LegalSection('Para qué usamos tus datos',
        'Finalidades necesarias para el servicio:\n'
            '• Crear, autenticar y mantener tu cuenta, y verificar que eres mayor de 18 años.\n'
            '• Calcular tu compatibilidad musical y mostrarte personas y coincidencias afines.\n'
            '• Mostrar a tus amigos y conexiones lo que escuchas, según tus ajustes de privacidad.\n'
            '• Operar los chats, los juegos, el ranking por temporadas, las recompensas y la tienda.\n'
            '• Enviarte notificaciones que hayas activado (mensajes, amistades, ranking).\n'
            '• Proteger la plataforma: detectar fraudes, abusos y atender reportes.\n'
            'Finalidades adicionales: mejorar la experiencia y estabilidad de la app mediante análisis agregado y sin identificarte. '
            'Si no quieres que usemos tus datos para estas finalidades adicionales, puedes pedirlo en cualquier momento.\n'
            'No vendemos tus datos personales ni los utilizamos para publicidad de terceros.'),
    LegalSection('Con quién compartimos tus datos',
        '• Otras personas usuarias: tu nombre de usuario, foto, ciudad, edad (si decides mostrarla), rango y lo que decidas hacer visible son vistos por otras personas de la app. Lo que escuchas lo ven solo tus amigos y conexiones.\n'
            '• Proveedores que nos ayudan a operar: Supabase (almacenamiento, base de datos y autenticación), MetaBrainz/ListenBrainz (historial de escucha que tú conectas voluntariamente), Spotify (búsqueda del catálogo de canciones) y Deezer (muestras de audio de 30 segundos).\n'
            '• Autoridades: cuando exista un requerimiento legal fundado y motivado.\n'
            'Algunos de estos proveedores pueden almacenar o procesar datos fuera de México; al aceptar este aviso consientes dichas transferencias, que se realizan únicamente para prestar el servicio.'),
    LegalSection('Cuánto tiempo conservamos tus datos',
        'Conservamos tus datos mientras tu cuenta esté activa. Al eliminar tu cuenta borramos tu perfil, preferencias, historial de escucha y actividad asociada, salvo lo que debamos conservar por obligación legal. '
            'El historial de escucha importado se conserva hasta 90 días y se borra de inmediato si desconectas ListenBrainz.'),
    LegalSection('Cómo protegemos tu información',
        'Aplicamos medidas técnicas y administrativas razonables: conexiones cifradas, contraseñas almacenadas con hash seguro, controles de acceso por usuario en la base de datos, límite de intentos de inicio de sesión y verificación en dos pasos opcional. '
            'Ningún sistema es infalible; si ocurriera una vulneración que afecte tus derechos, te lo notificaremos.'),
    LegalSection('Tus derechos (ARCO) y cómo ejercerlos',
        'Tienes derecho a Acceder a tus datos, Rectificarlos si son inexactos, Cancelarlos y Oponerte a su tratamiento. También puedes revocar tu consentimiento o limitar el uso de tus datos.\n'
            'Desde la app puedes: editar tu perfil y tus datos (Ajustes → Editar perfil), cambiar quién te ve (Ajustes → Privacidad), desconectar ListenBrainz y eliminar tu cuenta por completo (Ajustes → Cuenta). '
            'Para cualquier otra solicitud, contacta al equipo de Spectrum por los medios de contacto de la app y te responderemos en un máximo de 20 días hábiles.'),
    LegalSection('Almacenamiento en tu dispositivo',
        'Spectrum guarda en tu dispositivo preferencias como el tema, tu sesión y la aceptación de este aviso. No usamos cookies de rastreo ni publicidad.'),
    LegalSection('Personas menores de edad',
        'Spectrum es solo para personas mayores de 18 años. Si detectamos una cuenta de una persona menor de edad, la eliminaremos.'),
    LegalSection('Cambios a este aviso',
        'Podemos actualizar este aviso. Si el cambio es importante, te lo mostraremos de nuevo en la app y te pediremos aceptarlo otra vez antes de continuar.'),
  ];

  static const List<LegalSection> data = [
    LegalSection('Consentimiento',
        'Al marcar la casilla de aceptación autorizas el tratamiento de tus datos personales descrito en el Aviso de privacidad, '
            'incluido el uso de tu historial de escucha musical si decides conectarlo y la transferencia a los proveedores mencionados. '
            'Puedes retirar tu consentimiento en cualquier momento eliminando tu cuenta o desconectando los servicios que hayas vinculado.'),
    LegalSection('Quién puede usar Spectrum',
        'Debes ser mayor de 18 años y proporcionar información verdadera. Solo puedes tener una cuenta y no puedes cederla a otra persona.'),
    LegalSection('Tu cuenta y tu seguridad',
        'Eres responsable de la actividad que ocurra en tu cuenta y de mantener segura tu contraseña. '
            'Te recomendamos activar la verificación en dos pasos. Avísanos si sospechas un acceso no autorizado.'),
    LegalSection('Uso aceptable',
        'No uses Spectrum para acosar, amenazar, discriminar, suplantar identidades, enviar spam, compartir contenido sexual, violento, ilegal o que vulnere derechos de terceros, '
            'ni para obtener datos de otras personas, automatizar el uso de la app o intentar acceder a cuentas ajenas. '
            'Puedes bloquear y reportar a otras personas. Podemos advertir, suspender o eliminar cuentas que incumplan estas reglas.'),
    LegalSection('Contenido que compartes',
        'Conservas la titularidad de tus fotos, mensajes y descripciones. Nos autorizas a almacenarlos y mostrarlos a las personas que elijas para que el servicio funcione. '
            'Eres responsable de contar con los derechos sobre lo que publicas.'),
    LegalSection('Servicios y contenido de terceros',
        'La música, portadas y audios provienen de servicios de terceros (Spotify, Deezer, ListenBrainz/MetaBrainz, Cover Art Archive). '
            'Ese contenido pertenece a sus titulares, se rige por los términos de cada servicio y su disponibilidad puede cambiar sin previo aviso. '
            'Spectrum no es una plataforma de reproducción de música completa.'),
    LegalSection('Puntos, rangos y recompensas',
        'Los puntos, monedas, rangos e insignias son elementos de juego: no tienen valor monetario, no son transferibles ni canjeables por dinero y pueden ajustarse si se detecta trampa o uso indebido.'),
    LegalSection('Disponibilidad del servicio',
        'Hacemos lo posible por mantener Spectrum disponible, pero puede haber interrupciones, errores o cambios en las funciones. '
            'El servicio se ofrece "tal cual", sin garantías de disponibilidad continua.'),
    LegalSection('Limitación de responsabilidad',
        'Spectrum no se hace responsable de las interacciones entre personas usuarias fuera de la app ni de la conducta de terceros. '
            'Ten cuidado al compartir información personal y reporta cualquier comportamiento inapropiado.'),
    LegalSection('Cambios y terminación',
        'Podemos modificar estos términos; te avisaremos de los cambios relevantes. Puedes dejar de usar Spectrum y eliminar tu cuenta cuando quieras. '
            'Estos términos se rigen por las leyes de los Estados Unidos Mexicanos.'),
  ];
}

class LegalSection {
  const LegalSection(this.title, this.body);
  final String title;
  final String body;
}
