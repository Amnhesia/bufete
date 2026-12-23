/// Márgenes de página, en puntos tipográficos.
library;

const puntosPorCm = 72 / 2.54;

class Margenes {
  const Margenes({
    this.superior = 70.9,
    this.inferior = 70.9,
    this.izquierdo = 85,
    this.derecho = 70.9,
    this.cabecera = 35.4,
    this.pie = 35.4,
  });

  /// De centímetros, con los valores que ofrece el menú.
  const Margenes.cm({
    required double superior,
    required double inferior,
    required double izquierdo,
    required double derecho,
  }) : this(
         superior: superior * puntosPorCm,
         inferior: inferior * puntosPorCm,
         izquierdo: izquierdo * puntosPorCm,
         derecho: derecho * puntosPorCm,
       );

  /// Por defecto: 2,5 cm y 3 cm a la izquierda para el anillado.
  final double superior;
  final double inferior;
  final double izquierdo;
  final double derecho;

  /// Distancia del borde a la cabecera y al pie.
  final double cabecera;
  final double pie;

  double de(Borde b) => switch (b) {
    Borde.superior => superior,
    Borde.inferior => inferior,
    Borde.izquierdo => izquierdo,
    Borde.derecho => derecho,
  };

  Margenes con(Borde b, double puntos) => Margenes(
    superior: b == Borde.superior ? puntos : superior,
    inferior: b == Borde.inferior ? puntos : inferior,
    izquierdo: b == Borde.izquierdo ? puntos : izquierdo,
    derecho: b == Borde.derecho ? puntos : derecho,
    cabecera: cabecera,
    pie: pie,
  );

  /// Los mismos bordes, con la cabecera y el pie donde los tiene [otros].
  Margenes conCabeceraDe(Margenes otros) => Margenes(
    superior: superior,
    inferior: inferior,
    izquierdo: izquierdo,
    derecho: derecho,
    cabecera: otros.cabecera,
    pie: otros.pie,
  );

  static Margenes? desde(Object? m) {
    if (m is! Map) return null;
    double? v(Borde b) => (m[b.name] as num?)?.toDouble();
    final [s, i, z, d] = [v(Borde.superior), v(Borde.inferior), v(Borde.izquierdo), v(Borde.derecho)];
    if (s == null || i == null || z == null || d == null) return null;
    return Margenes(superior: s, inferior: i, izquierdo: z, derecho: d);
  }

  Map<String, double> toMap() => {for (final b in Borde.values) b.name: (de(b) * 100).roundToDouble() / 100};

  @override
  bool operator ==(Object other) =>
      other is Margenes &&
      other.superior == superior &&
      other.inferior == inferior &&
      other.izquierdo == izquierdo &&
      other.derecho == derecho &&
      other.cabecera == cabecera &&
      other.pie == pie;

  @override
  int get hashCode => Object.hash(superior, inferior, izquierdo, derecho, cabecera, pie);
}

enum Borde {
  superior('Superior'),
  inferior('Inferior'),
  izquierdo('Izquierdo'),
  derecho('Derecho');

  const Borde(this.etiqueta);
  final String etiqueta;

  bool get horizontal => this == izquierdo || this == derecho;

  Borde get opuesto => switch (this) {
    superior => inferior,
    inferior => superior,
    izquierdo => derecho,
    derecho => izquierdo,
  };
}

/// «2,5 cm», como los escribe Word en español.
String enCm(double puntos) => '${numeroCm(puntos)} cm';

/// «2,5» o «1,27»: hasta dos decimales, sin ceros de sobra.
String numeroCm(double puntos) =>
    (puntos / puntosPorCm).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceFirst('.', ',');

/// Al arrastrar en la regla se avanza de milímetro en milímetro.
double alMilimetro(double puntos) => (puntos / puntosPorCm * 10).round() / 10 * puntosPorCm;

/// Los del menú, con los nombres de Word.
const margenesPredefinidos = <String, Margenes>{
  'Normal': Margenes(),
  'Estrecho': Margenes.cm(superior: 1.27, inferior: 1.27, izquierdo: 1.27, derecho: 1.27),
  'Moderado': Margenes.cm(superior: 2.54, inferior: 2.54, izquierdo: 1.91, derecho: 1.91),
  'Ancho': Margenes.cm(superior: 2.54, inferior: 2.54, izquierdo: 5.08, derecho: 5.08),
};
