// File: lib/screens/dashboard_screen/models.dart
import 'formatters.dart';

class MemberStat {
  const MemberStat(
      this.name,
      this.meals,
      this.cost,
      this.paid,
      this.balance, {
        this.isCurrentUser = false,
      });

  final String name;
  final double meals;
  final int cost;
  final int paid;
  final int balance;
  final bool isCurrentUser;

  String get mealsText => formatMeals(meals);
}
