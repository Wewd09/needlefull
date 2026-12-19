import 'package:flutter/material.dart';

import '../models/team_member.dart';
import '../services/team_service.dart';
import '../widgets/ui_bits.dart';

enum _TeamFilter { all, onShift, offDuty }

/// Team tab with full Firestore-backed employee CRUD for shop managers.
class AdminTeamTab extends StatefulWidget {
  final TeamBackend? teamBackend;

  const AdminTeamTab({super.key, this.teamBackend});

  @override
  State<AdminTeamTab> createState() => _AdminTeamTabState();
}

class _AdminTeamTabState extends State<AdminTeamTab> {
  final _searchCtrl = TextEditingController();
  _TeamFilter _filter = _TeamFilter.all;

  TeamBackend get _backend => widget.teamBackend ?? FirebaseTeamBackend.instance;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreateSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _EmployeeFormSheet(
        onSave: ({
          required String displayName,
          required String email,
          required String jobTitle,
          required String phone,
          required bool onShift,
          required String role,
        }) async {
          await _backend.createEmployee(
            displayName: displayName,
            email: email,
            jobTitle: jobTitle,
            phone: phone,
            onShift: onShift,
          );
        },
      ),
    );
  }

  Future<void> _openEditSheet(TeamMember member) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _EmployeeFormSheet(
        existing: member,
        onSave: ({
          required String displayName,
          required String email,
          required String jobTitle,
          required String phone,
          required bool onShift,
          required String role,
        }) async {
          await _backend.updateEmployee(
            member,
            displayName: displayName,
            email: email,
            jobTitle: jobTitle,
            phone: phone,
            onShift: onShift,
            role: role,
          );
        },
        onDelete: () => _confirmAndDelete(member),
      ),
    );
  }

  Future<void> _toggleShift(TeamMember member) async {
    try {
      await _backend.toggleOnShift(member, !member.onShift);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update shift status: $e')),
      );
    }
  }

  Future<void> _confirmAndDelete(TeamMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Remove employee'),
        content: Text(
          'Remove ${member.effectiveName} (${member.email}) from your team? '
          'They will no longer have staff access.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
              foregroundColor: Theme.of(dialogCtx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await _backend.deleteEmployee(member);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed ${member.effectiveName}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove employee: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    return StreamBuilder<List<TeamMember>>(
      stream: _backend.watchEmployees(),
      builder: (context, snapshot) {
        final allMembers = snapshot.data ?? const <TeamMember>[];
        final onShiftCount = allMembers.where((m) => m.onShift).length;

        final filtered = allMembers.where((m) {
          if (_filter == _TeamFilter.onShift && !m.onShift) return false;
          if (_filter == _TeamFilter.offDuty && m.onShift) return false;
          if (query.isEmpty) return true;
          return m.effectiveName.toLowerCase().contains(query) ||
              m.email.toLowerCase().contains(query) ||
              m.jobTitle.toLowerCase().contains(query) ||
              m.phone.toLowerCase().contains(query);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your team', style: theme.textTheme.titleLarge),
                      Text(
                        'Good work starts with a great team.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  key: const ValueKey('add-employee-button'),
                  onPressed: _openCreateSheet,
                  icon: const Icon(Icons.person_add_outlined, size: 18),
                  label: const Text('Add employee'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    value: '${allMembers.length}',
                    label: 'Team members',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(
                    value: onShiftCount < 10
                        ? '0$onShiftCount'
                        : '$onShiftCount',
                    label: 'On shift today',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by name, email, or role',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('All staff (${allMembers.length})'),
                  selected: _filter == _TeamFilter.all,
                  onSelected: (_) => setState(() => _filter = _TeamFilter.all),
                ),
                ChoiceChip(
                  label: Text('On shift ($onShiftCount)'),
                  selected: _filter == _TeamFilter.onShift,
                  onSelected: (_) =>
                      setState(() => _filter = _TeamFilter.onShift),
                ),
                ChoiceChip(
                  label: Text(
                    'Off duty (${allMembers.length - onShiftCount})',
                  ),
                  selected: _filter == _TeamFilter.offDuty,
                  onSelected: (_) =>
                      setState(() => _filter = _TeamFilter.offDuty),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Could not load employees.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        allMembers.isEmpty
                            ? 'No employees added yet'
                            : 'No matching team members',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        allMembers.isEmpty
                            ? 'Add tailors and staff so they can sign in and collaborate.'
                            : 'Try another search term or filter.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      if (allMembers.isEmpty) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _openCreateSheet,
                          icon: const Icon(Icons.person_add_outlined),
                          label: const Text('Add first employee'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (int i = 0; i < filtered.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _EmployeeTile(
                        member: filtered[i],
                        onTap: () => _openEditSheet(filtered[i]),
                        onToggleShift: () => _toggleShift(filtered[i]),
                        onDelete: () => _confirmAndDelete(filtered[i]),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _EmployeeTile extends StatelessWidget {
  final TeamMember member;
  final VoidCallback onTap;
  final VoidCallback onToggleShift;
  final VoidCallback onDelete;

  const _EmployeeTile({
    required this.member,
    required this.onTap,
    required this.onToggleShift,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      member.jobTitle,
      member.email,
      if (member.phone.isNotEmpty) member.phone,
    ];

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(child: Text(member.initials)),
      title: Text(
        member.effectiveName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${subtitleParts.join(' • ')}\n${member.workloadLabel}',
      ),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onToggleShift,
            child: TagChip(
              member.onShift ? 'On shift' : 'Off duty',
              filled: member.onShift,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (action) {
              switch (action) {
                case 'edit':
                  onTap();
                  break;
                case 'shift':
                  onToggleShift();
                  break;
                case 'delete':
                  onDelete();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Edit'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
              PopupMenuItem(
                value: 'shift',
                child: ListTile(
                  leading: const Icon(Icons.schedule_outlined),
                  title: Text(
                    member.onShift ? 'Mark off duty' : 'Mark on shift',
                  ),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Remove',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

typedef _SaveEmployeeCallback = Future<void> Function({
  required String displayName,
  required String email,
  required String jobTitle,
  required String phone,
  required bool onShift,
  required String role,
});

class _EmployeeFormSheet extends StatefulWidget {
  final TeamMember? existing;
  final _SaveEmployeeCallback onSave;
  final Future<void> Function()? onDelete;

  const _EmployeeFormSheet({
    this.existing,
    required this.onSave,
    this.onDelete,
  });

  @override
  State<_EmployeeFormSheet> createState() => _EmployeeFormSheetState();
}

class _EmployeeFormSheetState extends State<_EmployeeFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _jobTitleCtrl;
  late final TextEditingController _phoneCtrl;
  late bool _onShift;
  late String _role;
  bool _saving = false;
  String? _error;

  static const _presetTitles = [
    'Senior tailor',
    'Tailor',
    'Service staff',
    'Pattern maker',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.displayName ?? '');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _jobTitleCtrl = TextEditingController(text: e?.jobTitle ?? 'Tailor');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _onShift = e?.onShift ?? true;
    _role = e?.role ?? 'employee';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _jobTitleCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.onSave(
        displayName: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        jobTitle: _jobTitleCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        onShift: _onShift,
        role: _role,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.existing != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit employee' : 'Add employee',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('employee-name-field'),
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Enter the employee name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('employee-email-field'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final text = v?.trim() ?? '';
                  if (text.isEmpty || !text.contains('@')) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('employee-title-field'),
                controller: _jobTitleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Job title',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Enter a job title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final preset in _presetTitles)
                    ActionChip(
                      label: Text(preset),
                      onPressed: () => setState(() {
                        _jobTitleCtrl.text = preset;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('employee-phone-field'),
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('On shift today'),
                value: _onShift,
                onChanged: (v) => setState(() => _onShift = v),
              ),
              if (isEditing)
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(
                    labelText: 'Account role',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'employee',
                      child: Text('Employee (Staff)'),
                    ),
                    DropdownMenuItem(
                      value: 'admin',
                      child: Text('Manager (Admin)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _role = v);
                  },
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('employee-save-button'),
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Saving...'
                      : isEditing
                          ? 'Save changes'
                          : 'Add employee',
                ),
              ),
              if (isEditing && widget.onDelete != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: _saving
                      ? null
                      : () async {
                          Navigator.of(context).pop();
                          await widget.onDelete!();
                        },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove employee'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
