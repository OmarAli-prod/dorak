/// Local, development-only identity. It does not authenticate the member.
final class MemberIdentity {
  const MemberIdentity({required this.memberId, this.displayName});

  final String memberId;
  final String? displayName;
}
