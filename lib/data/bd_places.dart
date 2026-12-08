// File: lib/data/bd_places.dart
import '../models/mess.dart';

/// Coordinates are approximate (good enough to centre the map).
/// Add more places here any time, e.g. Chattogram, Sylhet...
class BdPlaces {
  BdPlaces._();

  static const areas = <Place>[
    Place('Mirpur-10', 'Dhaka, Bangladesh', 23.8069, 90.3687, PlaceKind.area),
    Place('Dhanmondi', 'Dhaka, Bangladesh', 23.7461, 90.3742, PlaceKind.area),
    Place('Uttara', 'Dhaka, Bangladesh', 23.8759, 90.3795, PlaceKind.area),
    Place('Mohammadpur', 'Dhaka, Bangladesh', 23.7662, 90.3589, PlaceKind.area),
    Place('Motijheel', 'Dhaka, Bangladesh', 23.7330, 90.4172, PlaceKind.area),
    Place('Badda', 'Dhaka, Bangladesh', 23.7806, 90.4258, PlaceKind.area),
    Place('Farmgate', 'Dhaka, Bangladesh', 23.7561, 90.3872, PlaceKind.area),
    Place('Rampura', 'Dhaka, Bangladesh', 23.7616, 90.4254, PlaceKind.area),
    Place('Khilgaon', 'Dhaka, Bangladesh', 23.7517, 90.4272, PlaceKind.area),
    Place('Gulshan', 'Dhaka, Bangladesh', 23.7925, 90.4078, PlaceKind.area),
    Place('Banani', 'Dhaka, Bangladesh', 23.7937, 90.4066, PlaceKind.area),
    Place('Bashundhara R/A', 'Dhaka, Bangladesh', 23.8193, 90.4526, PlaceKind.area),
  ];

  static const universities = <Place>[
    Place('Dhaka University', 'Shahbag, Dhaka', 23.7335, 90.3924, PlaceKind.university),
    Place('BUET', 'Paltan, Dhaka', 23.7266, 90.3925, PlaceKind.university),
    Place('BRAC University', 'Mohakhali, Dhaka', 23.7807, 90.4072, PlaceKind.university),
    Place('NSU — North South University', 'Bashundhara, Dhaka', 23.8151, 90.4258, PlaceKind.university),
    Place('AIUB', 'Kuratoli, Dhaka', 23.8231, 90.4207, PlaceKind.university),
    Place('UIU — United International Univ.', 'Badda, Dhaka', 23.7981, 90.4497, PlaceKind.university),
    Place('Stamford University', 'Siddeswari, Dhaka', 23.7440, 90.4090, PlaceKind.university),
    Place('BUBT', 'Rupnagar, Mirpur, Dhaka', 23.8305, 90.3541, PlaceKind.university),
    Place('Jahangirnagar University', 'Savar, Dhaka', 23.8795, 90.2672, PlaceKind.university),
  ];
}