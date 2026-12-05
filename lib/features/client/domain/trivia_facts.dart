import 'entities/client_entities.dart';

/// Preguntas de cultura musical general (datos reales, no canciones).
/// Son muchas a propósito: así una partida rara vez repite preguntas y las
/// que ya acertaste hace poco no vuelven a sumar puntos.
const List<GameQuestion> triviaFacts = [
  GameQuestion(
      prompt: '¿Cuántas cuerdas tiene un violín?',
      options: ['3', '4', '5', '6'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento tiene teclas blancas y negras?',
      options: ['Flauta', 'Tambor', 'Piano', 'Trompeta'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Cómo se llama la persona que dirige una orquesta?',
      options: ['Director', 'Productor', 'Solista', 'Locutor'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Cuántas notas musicales básicas hay?',
      options: ['5', '6', '7', '8'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué género nació en Nueva Orleans?',
      options: ['Jazz', 'Reggae', 'Techno', 'Flamenco'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué instrumento es de viento-madera?',
      options: ['Trombón', 'Clarinete', 'Tuba', 'Trompeta'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué significa "piano" en una partitura?',
      options: ['Fuerte', 'Suave', 'Rápido', 'Lento'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué país es famoso por el mariachi?',
      options: ['Brasil', 'España', 'México', 'Cuba'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Cuántos músicos hay en un cuarteto?',
      options: ['2', '3', '4', '5'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué instrumento tiene 6 cuerdas normalmente?',
      options: ['Violín', 'Guitarra', 'Arpa', 'Bajo'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué género musical nació en Jamaica?',
      options: ['Reggae', 'Tango', 'Salsa', 'Polka'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué país es la cuna del tango?',
      options: ['México', 'Argentina', 'Chile', 'España'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué banda lanzó el álbum "Abbey Road"?',
      options: ['The Rolling Stones', 'The Beatles', 'Queen', 'Pink Floyd'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Quién es conocido como el "Rey del Pop"?',
      options: ['Elvis Presley', 'Prince', 'Michael Jackson', 'Justin Timberlake'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Quién es conocido como el "Rey del Rock and Roll"?',
      options: ['Chuck Berry', 'Elvis Presley', 'Little Richard', 'Buddy Holly'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿De qué país es la banda ABBA?',
      options: ['Noruega', 'Dinamarca', 'Suecia', 'Finlandia'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué cantante colombiana es famosa por "Hips Don\'t Lie"?',
      options: ['Karol G', 'Shakira', 'Maluma', 'Juanes'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Cuántos integrantes tenían The Beatles?',
      options: ['3', '4', '5', '6'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento toca Carlos Santana?',
      options: ['Piano', 'Batería', 'Guitarra', 'Saxofón'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿En qué país nació la bossa nova?',
      options: ['Portugal', 'Argentina', 'Brasil', 'Cuba'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué género es característico de Bob Marley?',
      options: ['Salsa', 'Reggae', 'Blues', 'Country'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Cómo se llama la flauta andina hecha con varios tubos?',
      options: ['Ocarina', 'Zampoña', 'Armónica', 'Flauta dulce'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué cantante lanzó el álbum "Thriller"?',
      options: ['Prince', 'Michael Jackson', 'Madonna', 'Lionel Richie'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué significa "forte" en una partitura?',
      options: ['Suave', 'Rápido', 'Fuerte', 'Lento'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué significa "allegro"?',
      options: ['Lento', 'Rápido y alegre', 'Muy suave', 'Triste'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué significa "adagio"?',
      options: ['Rápido', 'Fuerte', 'Lento', 'Alegre'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Cuántas líneas tiene un pentagrama?',
      options: ['4', '5', '6', '7'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento tiene 88 teclas?',
      options: ['Guitarra', 'Violonchelo', 'Piano', 'Arpa'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué clave se usa normalmente para las notas agudas?',
      options: ['Clave de fa', 'Clave de sol', 'Clave de do', 'Clave de re'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué festival de música se celebra en el desierto de California?',
      options: ['Glastonbury', 'Coachella', 'Tomorrowland', 'Lollapalooza'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿En qué país se celebra el festival Tomorrowland?',
      options: ['Países Bajos', 'Alemania', 'Bélgica', 'Francia'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Quién compuso la "Novena Sinfonía" con la "Oda a la alegría"?',
      options: ['Mozart', 'Bach', 'Beethoven', 'Chopin'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Quién compuso "Las cuatro estaciones"?',
      options: ['Vivaldi', 'Haendel', 'Chaikovski', 'Liszt'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Quién compuso "La flauta mágica"?',
      options: ['Haydn', 'Mozart', 'Schubert', 'Brahms'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Quién compuso "El lago de los cisnes"?',
      options: ['Chaikovski', 'Stravinski', 'Rajmáninov', 'Debussy'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿De qué país era el compositor Frédéric Chopin?',
      options: ['Francia', 'Alemania', 'Polonia', 'Rusia'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué banda británica cantó "Bohemian Rhapsody"?',
      options: ['Queen', 'Genesis', 'The Who', 'Oasis'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Quién era el cantante de Queen?',
      options: ['Brian May', 'Freddie Mercury', 'Roger Taylor', 'David Bowie'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿A quién se le conoce como "El Sol de México"?',
      options: ['Alejandro Fernández', 'Luis Miguel', 'Juan Gabriel', 'Vicente Fernández'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿A quién se le conoce como "El Divo de Juárez"?',
      options: ['Juan Gabriel', 'Pedro Infante', 'José José', 'Marco Antonio Solís'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿A quién se le conoce como "El Príncipe de la Canción"?',
      options: ['Armando Manzanero', 'José José', 'Emmanuel', 'Joan Sebastian'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué cantante británica lanzó el álbum "21"?',
      options: ['Amy Winehouse', 'Adele', 'Dua Lipa', 'Sia'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué cantante lanzó "Shape of You"?',
      options: ['Shawn Mendes', 'Ed Sheeran', 'Sam Smith', 'Harry Styles'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué artista lanzó el álbum "Folklore" en 2020?',
      options: ['Billie Eilish', 'Taylor Swift', 'Lorde', 'Olivia Rodrigo'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué cantante lanzó "Bad Guy"?',
      options: ['Billie Eilish', 'Dua Lipa', 'Lorde', 'Halsey'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿De qué país es el grupo de K-pop BTS?',
      options: ['Japón', 'China', 'Corea del Sur', 'Tailandia'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿De qué país es Bad Bunny?',
      options: ['República Dominicana', 'Cuba', 'Puerto Rico', 'México'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿De qué país es el cantante J Balvin?',
      options: ['Colombia', 'Venezuela', 'Panamá', 'Ecuador'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué banda irlandesa tiene como vocalista a Bono?',
      options: ['Coldplay', 'U2', 'The Cranberries', 'Muse'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué banda lanzó "The Dark Side of the Moon"?',
      options: ['Led Zeppelin', 'Pink Floyd', 'Deep Purple', 'Yes'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Quién era el vocalista de Nirvana?',
      options: ['Eddie Vedder', 'Kurt Cobain', 'Chris Cornell', 'Layne Staley'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué ciudad es considerada la cuna del grunge?',
      options: ['Seattle', 'Chicago', 'Nashville', 'Miami'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué ciudad de Estados Unidos es famosa por la música country?',
      options: ['Dallas', 'Nashville', 'Denver', 'Atlanta'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿En qué ciudad nació el hip hop?',
      options: ['Los Ángeles', 'Chicago', 'Nueva York', 'Atlanta'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué género electrónico surgió en Detroit en los años 80?',
      options: ['Techno', 'Salsa', 'Folk', 'Ska'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿De qué país es el fado?',
      options: ['España', 'Italia', 'Portugal', 'Grecia'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿De qué país es el flamenco?',
      options: ['Portugal', 'España', 'México', 'Argentina'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿De qué país es originaria la samba?',
      options: ['Colombia', 'Brasil', 'Perú', 'Venezuela'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿De qué país es originaria la cumbia?',
      options: ['México', 'Colombia', 'Perú', 'Argentina'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento se asocia con el mariachi?',
      options: ['Sitar', 'Trompeta', 'Gaita', 'Banjo'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿De qué país es el instrumento llamado sitar?',
      options: ['China', 'Japón', 'India', 'Turquía'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué instrumento tradicional escocés se toca soplando una bolsa?',
      options: ['Gaita', 'Ocarina', 'Acordeón', 'Banjo'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Cuántas cuerdas tiene normalmente un bajo eléctrico estándar?',
      options: ['3', '4', '5', '6'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Cuál es el instrumento más grande de la familia de las cuerdas frotadas?',
      options: ['Violín', 'Viola', 'Violonchelo', 'Contrabajo'],
      correctIndex: 3),
  GameQuestion(
      prompt: '¿Qué instrumento se toca con baquetas?',
      options: ['Flauta', 'Batería', 'Violín', 'Arpa'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento de viento-metal tiene una vara deslizante?',
      options: ['Trombón', 'Clarinete', 'Oboe', 'Flauta'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Cuál es la voz masculina más grave?',
      options: ['Tenor', 'Barítono', 'Bajo', 'Contratenor'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Cuál es la voz femenina más aguda?',
      options: ['Contralto', 'Mezzosoprano', 'Soprano', 'Tenor'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Cómo se llama el género teatral cantado típico de Italia?',
      options: ['Zarzuela', 'Ópera', 'Musical', 'Cabaret'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Cuántos músicos hay en un trío?',
      options: ['2', '3', '4', '5'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué cantante lanzó "Despacito" junto a Daddy Yankee?',
      options: ['Ozuna', 'Luis Fonsi', 'Nicky Jam', 'Wisin'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Quién canta "Vivir mi vida"?',
      options: ['Marc Anthony', 'Romeo Santos', 'Enrique Iglesias', 'Juanes'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿De qué país es el grupo Soda Stereo?',
      options: ['Chile', 'Uruguay', 'Argentina', 'México'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿De qué país es el grupo Maná?',
      options: ['Colombia', 'México', 'España', 'Chile'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿De qué país es el cantante Juanes?',
      options: ['Venezuela', 'Colombia', 'Perú', 'Panamá'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿En qué país se celebra el Festival de Viña del Mar?',
      options: ['Argentina', 'Perú', 'Chile', 'Uruguay'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿En qué ciudad nació el festival Rock in Rio?',
      options: ['São Paulo', 'Río de Janeiro', 'Brasilia', 'Salvador'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué premio entrega la industria discográfica con un gramófono dorado?',
      options: ['Oscar', 'Grammy', 'Emmy', 'Tony'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué dispositivo de Apple lanzado en 2001 guardaba música?',
      options: ['Walkman', 'iPod', 'Discman', 'Zune'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué formato de música se lee con un láser?',
      options: ['Casete', 'Vinilo', 'CD', '8 pistas'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué aparato de Sony popularizó escuchar casetes caminando?',
      options: ['Walkman', 'Discman', 'Gramola', 'Radio'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué plataforma de música es de origen sueco?',
      options: ['Deezer', 'Spotify', 'Tidal', 'Pandora'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué plataforma de música es de origen francés?',
      options: ['Spotify', 'Tidal', 'Deezer', 'Napster'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Cuántos tiempos tiene un compás de 3/4?',
      options: ['2', '3', '4', '6'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Cómo se llama el conjunto de varias notas que suenan a la vez?',
      options: ['Escala', 'Acorde', 'Ritmo', 'Octava'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué nota musical viene después de "la"?',
      options: ['Do', 'Re', 'Si', 'Sol'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué nota musical viene después de "mi"?',
      options: ['Re', 'Fa', 'Sol', 'La'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué cantante cubana es conocida como "La Reina de la Salsa"?',
      options: ['Gloria Estefan', 'La Lupe', 'Celia Cruz', 'Olga Tañón'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué cantante lanzó el álbum "Lemonade" en 2016?',
      options: ['Rihanna', 'Beyoncé', 'Alicia Keys', 'SZA'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿A qué cantante de rock se le llama "The Boss"?',
      options: ['Bruce Springsteen', 'Bon Jovi', 'Bob Dylan', 'Tom Petty'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué cantautor ganó el Premio Nobel de Literatura en 2016?',
      options: ['Leonard Cohen', 'Bob Dylan', 'Paul Simon', 'Neil Young'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué banda cantaba "Hotel California"?',
      options: ['Eagles', 'Fleetwood Mac', 'The Doors', 'Journey'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué banda tiene como vocalista a Chris Martin?',
      options: ['Muse', 'Coldplay', 'Keane', 'Travis'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué rapero lanzó "Lose Yourself"?',
      options: ['Eminem', '50 Cent', 'Jay-Z', 'Drake'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Cómo se llama cantar sin acompañamiento instrumental?',
      options: ['Playback', 'A cappella', 'Falsete', 'Vibrato'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento tocaba Jimi Hendrix?',
      options: ['Bajo', 'Teclado', 'Guitarra eléctrica', 'Saxofón'],
      correctIndex: 2),
  GameQuestion(
      prompt: '¿Qué cantante es el gran ícono del tango?',
      options: ['Carlos Gardel', 'Astor Piazzolla', 'Atahualpa Yupanqui', 'Mercedes Sosa'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿A qué cantante argentina se le llamaba "La Negra"?',
      options: ['Violeta Parra', 'Mercedes Sosa', 'Susana Rinaldi', 'Soledad Pastorutti'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿De qué país era la cantautora Violeta Parra?',
      options: ['Chile', 'Argentina', 'Uruguay', 'Bolivia'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué género mexicano usa acordeón y bajo sexto?',
      options: ['Mariachi', 'Norteño', 'Son jarocho', 'Banda sinaloense'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento típico de Veracruz acompaña al son jarocho?',
      options: ['Jarana', 'Marimba', 'Charango', 'Cuatro'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿De qué país es el instrumento llamado didgeridoo?',
      options: ['Nueva Zelanda', 'Australia', 'India', 'Kenia'],
      correctIndex: 1),
  GameQuestion(
      prompt: '¿Qué instrumento de teclas usa tubos y es común en las iglesias?',
      options: ['Órgano', 'Acordeón', 'Melódica', 'Clavicordio'],
      correctIndex: 0),
  GameQuestion(
      prompt: '¿Qué tenor italiano cantó "Nessun dorma" en el Mundial de 1990?',
      options: ['Plácido Domingo', 'Luciano Pavarotti', 'Andrea Bocelli', 'José Carreras'],
      correctIndex: 1),
];
