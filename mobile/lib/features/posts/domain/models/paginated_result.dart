class PaginatedResult<T> {
  final List<T> items;
  final int totalElements;
  final int totalPages;
  final int currentPage;

  const PaginatedResult({
    required this.items,
    required this.totalElements,
    required this.totalPages,
    required this.currentPage,
  });
}

