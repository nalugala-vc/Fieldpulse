/// Section title in the manager jobs list (status group or calendar date).
class JobListGroupHeader {
  const JobListGroupHeader(this.label, {this.isDateSection = false});

  final String label;
  final bool isDateSection;
}
