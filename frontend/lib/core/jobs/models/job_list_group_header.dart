/// Section title in a jobs list (status group or calendar date).
class JobListGroupHeader {
  const JobListGroupHeader(this.label, {this.isDateSection = false});

  final String label;
  final bool isDateSection;
}
