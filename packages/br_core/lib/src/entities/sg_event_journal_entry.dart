// br_core — Journal d'événements : `SgEventJournalEntry` + `SgEventJournalPort`
// + `InMemorySgEventJournal` sont désormais fournis par le package SG
// `sg_event_journal` (promu depuis broccers/nono-cook). On ré-exporte le contrat
// canonique et on conserve ici les **actions métier Broccers** (le package ne
// fournit que des verbes génériques ; le domaine définit les siens).
//
// Philosophie inviolable : observability **bienveillante**. Tout est tracé pour
// comprendre et améliorer, jamais pour réprimander. Les alertes vont au manager,
// jamais à l'employé. Formulation hypothétique (« semble », « peut-être »).

export 'package:sg_event_journal/sg_event_journal.dart'
    show SgEventJournalEntry, SgEventJournalPort, InMemorySgEventJournal;

/// Actions canoniques **spécifiques Broccers** pour le journal.
///
/// Liste extensible : n'importe quel `action` String est accepté par le journal,
/// mais ces constantes garantissent la cohérence des types d'événements du domaine.
class SgEventActions {
  static const String employeeCreated = 'employee.created';
  static const String employeeRolesChanged = 'employee.roles_changed';
  static const String employeeWeeklyChanged = 'employee.weekly_changed';
  static const String shiftStarted = 'shift.started';
  static const String shiftEnded = 'shift.ended';
  static const String segmentOpened = 'segment.opened';
  static const String segmentClosed = 'segment.closed';
  static const String segmentRoleChanged = 'segment.role_changed';
  static const String breakStarted = 'break.started';
  static const String breakEnded = 'break.ended';
  static const String menuCardPublished = 'menu_card.published';
  static const String menuCardPdfExported = 'menu_card.pdf_exported';
  static const String shoppingItemChecked = 'shopping_item.checked';
  static const String questionAsked = 'question.asked';
  static const String complianceAlert = 'compliance.alert';

  SgEventActions._();
}
