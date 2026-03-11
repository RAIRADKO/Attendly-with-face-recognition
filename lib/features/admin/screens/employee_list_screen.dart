import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/features/admin/providers/admin_provider.dart';
import 'package:presensi_face/shared/models/profile_model.dart';

/// Admin screen for managing employees — search, list, CRUD, enrollment status.
class EmployeeListScreen extends ConsumerStatefulWidget {
  const EmployeeListScreen({super.key});

  @override
  ConsumerState<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends ConsumerState<EmployeeListScreen> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final employeesAsync = ref.watch(allEmployeesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Karyawan'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEmployeeDialog(),
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah'),
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Cari karyawan...',
                prefixIcon:
                    const Icon(Icons.search, color: AppTheme.textSecondary),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              style: const TextStyle(color: AppTheme.textPrimary),
              onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
            ),
          ),

          // Employee list
          Expanded(
            child: employeesAsync.when(
              data: (employees) {
                final filtered = employees
                    .where((e) =>
                        e.fullName.toLowerCase().contains(_searchQuery) ||
                        e.employeeId.toLowerCase().contains(_searchQuery))
                    .toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text(
                      'Tidak ada karyawan ditemukan',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final emp = filtered[index];
                    return _buildEmployeeItem(emp);
                  },
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppTheme.accentCyan),
              ),
              error: (e, _) => Center(
                child: Text('Error: $e',
                    style: const TextStyle(color: AppTheme.error)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeeItem(ProfileModel emp) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: emp.hasFaceRegistered
              ? AppTheme.success.withOpacity(0.2)
              : AppTheme.warning.withOpacity(0.2),
          child: Icon(
            emp.hasFaceRegistered ? Icons.face : Icons.face_retouching_off,
            color:
                emp.hasFaceRegistered ? AppTheme.success : AppTheme.warning,
          ),
        ),
        title: Text(
          emp.fullName,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        subtitle: Text(
          '${emp.employeeId} • ${emp.department ?? "—"} • ${emp.role}',
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (action) {
            switch (action) {
              case 'enroll':
                context.push('/admin/enroll/${emp.id}');
                break;
              case 'delete':
                _confirmDelete(emp);
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'enroll',
              child: Row(
                children: [
                  Icon(Icons.face, size: 18),
                  SizedBox(width: 8),
                  Text('Daftarkan Wajah'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 18, color: AppTheme.error),
                  SizedBox(width: 8),
                  Text('Nonaktifkan', style: TextStyle(color: AppTheme.error)),
                ],
              ),
            ),
          ],
        ),
        onTap: () => context.push('/admin/enroll/${emp.id}'),
      ),
    );
  }

  void _confirmDelete(ProfileModel emp) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardDark,
        title: const Text('Nonaktifkan Karyawan?',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: Text(
          'Apakah Anda yakin ingin menonaktifkan ${emp.fullName}?',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () async {
              await deleteEmployee(emp.id);
              ref.invalidate(allEmployeesProvider);
              if (mounted) Navigator.pop(context);
            },
            child:
                const Text('Nonaktifkan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAddEmployeeDialog() {
    final nameC = TextEditingController();
    final idC = TextEditingController();
    final deptC = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardDark,
        title: const Text('Tambah Karyawan',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameC,
                decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: idC,
                decoration: const InputDecoration(labelText: 'ID Karyawan'),
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: deptC,
                decoration: const InputDecoration(labelText: 'Departemen'),
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameC.text.isEmpty || idC.text.isEmpty) return;
              await createEmployee(
                email: '',
                password: '',
                fullName: nameC.text,
                employeeId: idC.text,
                department: deptC.text.isEmpty ? null : deptC.text,
              );
              ref.invalidate(allEmployeesProvider);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}
