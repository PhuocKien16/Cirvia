class RelationshipDto {
  final int userId;
  final String state;
  final int? requestId;
  final int? version;
  final bool blockedByMe;
  const RelationshipDto(this.userId, this.state, this.requestId, this.version,
      [this.blockedByMe = false]);
  factory RelationshipDto.fromJson(Map<String, dynamic> json) =>
      RelationshipDto(
          json['userId'] as int,
          json['state'] as String,
          json['requestId'] as int?,
          json['version'] as int?,
          json['blockedByMe'] as bool? ?? false);
}

class FriendRequestDto {
  final int id;
  final int version;
  final Map<String, dynamic> requester;
  final Map<String, dynamic> addressee;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  const FriendRequestDto(this.id, this.version, this.requester, this.addressee,
      this.status, this.createdAt, this.updatedAt);
  factory FriendRequestDto.fromJson(Map<String, dynamic> json) =>
      FriendRequestDto(
          json['id'] as int,
          json['version'] as int,
          json['requester'] as Map<String, dynamic>,
          json['addressee'] as Map<String, dynamic>,
          json['status'] as String,
          DateTime.parse(json['createdAt'] as String),
          DateTime.parse(json['updatedAt'] as String));
}
