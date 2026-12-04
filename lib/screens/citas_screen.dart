import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_config.dart';
import '../models/appointment.dart';
import '../models/studio_service.dart';
import '../navigation/tabs.dart';
import '../services/app_session.dart';
import '../services/appointment_service.dart';
import '../services/service_catalog_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_header.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/pill_button.dart';
import 'confirmacion_cita_screen.dart';
import 'perfil_screen.dart';

DateTime _initialBookingDay() {
  final today = DateUtils.dateOnly(DateTime.now());
  return today.weekday == DateTime.sunday
      ? today.add(const Duration(days: 1))
      : today;
}

class CitasScreen extends StatefulWidget {
  const CitasScreen({
    super.key,
    this.serviceId,
    this.serviceName,
    this.serviceCost,
    this.serviceDurationMinutes,
    this.appointment,
  });

  final int? serviceId;
  final String? serviceName;
  final double? serviceCost;
  final int? serviceDurationMinutes;
  final Appointment? appointment;

  @override
  State<CitasScreen> createState() => _CitasScreenState();
}

class _CitasScreenState extends State<CitasScreen> {
  DateTime _selectedDay = _initialBookingDay();
  DateTime? _selectedSlot;
  List<DateTime> _availableSlots = [];
  List<DateTime> _unavailableSlots = [];
  Map<String, bool> _weekAvailability = {};
  bool _loadingSlots = true;
  bool _booking = false;
  bool _loadingServices = false;
  String? _errorMessage;
  String? _serviceError;
  int _availabilityRequest = 0;
  double _servicePrice = AppConfig.signatureServicePrice;
  StudioService? _selectedService;
  List<StudioService> _editableServices = [];
  final TextEditingController _phoneController = TextEditingController();

  bool get _isEditing => widget.appointment != null;
  int get _serviceId =>
      _selectedService?.id ??
      int.tryParse(widget.appointment?.serviceId ?? '') ??
      widget.serviceId ??
      AppConfig.signatureServiceId;
  String get _serviceName =>
      _selectedService?.name ??
      widget.appointment?.serviceName ??
      widget.serviceName ??
      'Manicura y Esmaltado';
  int get _serviceDurationMinutes =>
      _selectedService?.durationMinutes ??
      widget.serviceDurationMinutes ??
      AppConfig.signatureServiceDuration.inMinutes;

  @override
  void initState() {
    super.initState();
    _servicePrice = widget.serviceCost ?? AppConfig.signatureServicePrice;
    final appointmentStart = widget.appointment?.start;
    if (appointmentStart != null) {
      _selectedDay = DateUtils.dateOnly(appointmentStart);
    }
    if (_isEditing) _loadEditableServices();
    _loadSlots();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadSlots() async {
    final request = ++_availabilityRequest;
    final day = _selectedDay;
    setState(() {
      _loadingSlots = true;
      _errorMessage = null;
      _selectedSlot = null;
      _weekAvailability = {};
    });
    try {
      final availability = await AppointmentService.instance.getAvailability(
        date: day,
        serviceId: _serviceId,
        appointmentId: widget.appointment?.id,
      );
      if (!mounted || request != _availabilityRequest) return;
      setState(() {
        _availableSlots = availability.all;
        _unavailableSlots = availability.unavailable;
        _weekAvailability = availability.days;
        if (availability.price != null) _servicePrice = availability.price!;
        _loadingSlots = false;
      });
    } on AppointmentServiceException catch (error) {
      if (!mounted || request != _availabilityRequest) return;
      setState(() {
        _errorMessage = error.message;
        _loadingSlots = false;
      });
    }
  }

  Future<void> _loadEditableServices() async {
    setState(() {
      _loadingServices = true;
      _serviceError = null;
    });
    try {
      final categories = await Future.wait([
        ServiceCatalogService.instance.loadServices(category: 'manicura'),
        ServiceCatalogService.instance.loadServices(category: 'pedicura'),
      ]);
      final servicesById = <int, StudioService>{
        for (final service in categories.expand((services) => services))
          service.id: service,
      };
      if (!mounted) return;
      setState(() {
        _editableServices = servicesById.values.toList()
          ..sort((first, second) => first.name.compareTo(second.name));
        _loadingServices = false;
      });
    } on ServiceCatalogException catch (error) {
      if (!mounted) return;
      setState(() {
        _serviceError = error.message;
        _loadingServices = false;
      });
    }
  }

  void _selectService(int serviceId) {
    StudioService? service;
    for (final item in _editableServices) {
      if (item.id == serviceId) {
        service = item;
        break;
      }
    }
    if (service == null) return;
    final selectedService = service;
    if (selectedService.id == _serviceId) return;
    setState(() {
      _selectedService = selectedService;
      _servicePrice = selectedService.cost;
    });
    _loadSlots();
  }

  void _selectDay(DateTime day) {
    final today = DateUtils.dateOnly(DateTime.now());
    if (day.isBefore(today) || day.weekday == DateTime.sunday) {
      return;
    }
    setState(() => _selectedDay = day);
    _loadSlots();
  }

  DateTime _weekStart(DateTime date) =>
      date.subtract(Duration(days: date.weekday - DateTime.monday));

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  bool _sameTime(DateTime first, DateTime second) =>
      _sameDay(first, second) &&
      first.hour == second.hour &&
      first.minute == second.minute;

  void _changeMonth(int offset) {
    final nextMonth = DateTime(_selectedDay.year, _selectedDay.month + offset);
    final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
    final day = DateTime(
      nextMonth.year,
      nextMonth.month,
      _selectedDay.day.clamp(1, lastDay),
    );
    final today = DateUtils.dateOnly(DateTime.now());
    _selectDay(day.isBefore(today) ? today : day);
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final chosen = await showDatePicker(
      context: context,
      initialDate: _selectedDay.isBefore(today) ? today : _selectedDay,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      selectableDayPredicate: (day) => day.weekday != DateTime.sunday,
    );
    if (chosen != null) _selectDay(chosen);
  }

  Future<void> _confirmAppointment() async {
    final slot = _selectedSlot;
    if (slot == null || _booking) return;
    final day = _selectedDay;
    setState(() {
      _booking = true;
      _errorMessage = null;
    });
    try {
      final session = AppSession.instance;
      if (session.authToken.isEmpty) {
        throw const AppointmentServiceException(
          'Inicia sesión para confirmar tu cita.',
        );
      }
      final appointment = widget.appointment == null
          ? await AppointmentService.instance.createAppointment(
              serviceId: _serviceId,
              date: day,
              time: slot,
              token: session.authToken,
              customerPhone: _phoneController.text,
            )
          : await AppointmentService.instance.updateAppointment(
              appointmentId: widget.appointment!.id,
              serviceId: _serviceId,
              date: day,
              time: slot,
              token: session.authToken,
            );
      if (!mounted) return;
      if (_isEditing) {
        Navigator.pop(context, true);
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ConfirmacionCitaScreen(appointment: appointment),
        ),
      );
    } on AppointmentServiceException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 409) {
        setState(() {
          _booking = false;
          _selectedSlot = null;
        });
        await _loadSlots();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Ese horario acaba de ocuparse. Actualizamos la disponibilidad.',
              ),
            ),
          );
        }
        return;
      }
      setState(() {
        _booking = false;
        _errorMessage = error.message;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _booking = false;
        _errorMessage = 'No pudimos confirmar la cita. Inténtalo nuevamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final month = DateFormat('MMMM yyyy', 'es').format(_selectedDay);
    final weekStart = _weekStart(_selectedDay);
    final today = DateUtils.dateOnly(DateTime.now());
    final morning = _availableSlots.where((slot) => slot.hour < 12).toList();
    final afternoon = _availableSlots.where((slot) => slot.hour >= 12).toList();
    final unavailableMorning = _unavailableSlots
        .where((slot) => slot.hour < 12)
        .toList();
    final unavailableAfternoon = _unavailableSlots
        .where((slot) => slot.hour >= 12)
        .toList();
    final canConfirm = _selectedSlot != null && !_booking && !_loadingSlots;
    final compactHeader = MediaQuery.sizeOf(context).width < 360;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              onProfileTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const PerfilScreen()),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Tooltip(
                            message: 'Atrás',
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.maybePop(context),
                              icon: const Icon(Icons.arrow_back, size: 16),
                              label: compactHeader
                                  ? const SizedBox.shrink()
                                  : const Text(
                                      'Atrás',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.text,
                                backgroundColor: AppTheme.surface,
                                side: BorderSide(
                                  color: AppTheme.text.withValues(alpha: 0.08),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                minimumSize: const Size(0, 46),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          _isEditing ? 'Editar cita' : 'Agendar cita',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTheme.titleStyle.copyWith(fontSize: 20),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_month_outlined),
                            style: IconButton.styleFrom(
                              backgroundColor: AppTheme.surface,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  _serviceCard(),
                  if (_isEditing) ...[
                    const SizedBox(height: 12),
                    if (_loadingServices)
                      const LinearProgressIndicator(color: AppTheme.accent)
                    else if (_serviceError != null)
                      _buildErrorCard(
                        message: _serviceError!,
                        onRetry: _loadEditableServices,
                      )
                    else
                      DropdownButtonFormField<int>(
                        initialValue:
                            _editableServices.any(
                              (service) => service.id == _serviceId,
                            )
                            ? _serviceId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Cambiar servicio',
                          prefixIcon: Icon(Icons.spa_outlined),
                        ),
                        items: _editableServices
                            .map(
                              (service) => DropdownMenuItem(
                                value: service.id,
                                child: Text(
                                  '${service.name} · ${NumberFormat.currency(name: AppConfig.currencyCode).format(service.cost)}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: _loadingServices
                            ? null
                            : (id) {
                                if (id != null) _selectService(id);
                              },
                      ),
                  ] else ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Teléfono (opcional)',
                        hintText: 'Ej. 656 123 4567',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: 23),
                  _sectionHeader('PASO 01', 'Selecciona Fecha'),
                  const SizedBox(height: 12),
                  _monthSelector(month, today),
                  const SizedBox(height: 12),
                  _dateStrip(weekStart, today),
                  const SizedBox(height: 25),
                  Row(
                    children: [
                      Expanded(
                        child: _sectionHeader('PASO 02', 'Horario Disponible'),
                      ),
                      Text(
                        'Hora del estudio',
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    _errorCard(),
                  ],
                  if (_loadingSlots)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.accent,
                        ),
                      ),
                    )
                  else if (_errorMessage != null)
                    const SizedBox.shrink()
                  else if (_availableSlots.isEmpty && _unavailableSlots.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'No hay horarios disponibles para esta fecha.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted),
                      ),
                    )
                  else ...[
                    const SizedBox(height: 14),
                    _timeGroup('MAÑANA', Icons.wb_sunny_outlined, [
                      ...morning,
                      ...unavailableMorning,
                    ]),
                    const SizedBox(height: 15),
                    _timeGroup('TARDE', Icons.nights_stay_outlined, [
                      ...afternoon,
                      ...unavailableAfternoon,
                    ]),
                  ],
                  const SizedBox(height: 22),
                  _specialistCard(),
                  const SizedBox(height: 18),
                  PillButton(
                    label: _booking
                        ? (_isEditing ? 'Guardando…' : 'Confirmando…')
                        : (_isEditing ? 'Guardar cambios' : 'Confirmar cita'),
                    icon: Icons.arrow_forward_rounded,
                    onPressed: canConfirm ? _confirmAppointment : null,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Cancelación gratuita hasta 24 horas antes',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavBar(
        selectedIndex: 1,
        onTap: (index) => openTab(context, index),
      ),
    );
  }

  Widget _serviceCard() {
    final price = NumberFormat.currency(name: AppConfig.currencyCode)
        .format(_servicePrice);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppTheme.text.withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipOval(
            child: Image.network(
              'https://images.unsplash.com/photo-1604654894610-df63bc536371?auto=format&fit=crop&w=240&q=80',
              width: 68,
              height: 68,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const CircleAvatar(
                radius: 34,
                backgroundColor: AppTheme.softPink,
                child: Icon(Icons.spa_outlined, color: AppTheme.accent),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SIGNATURE', style: AppTheme.labelStyle),
                const SizedBox(height: 4),
                Text(
                  _serviceName,
                  style: AppTheme.titleStyle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 5),
                Text(
                  '$_serviceDurationMinutes min  ·  $price',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String step, String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(step, style: AppTheme.labelStyle),
        const SizedBox(height: 3),
        Text(title, style: AppTheme.titleStyle.copyWith(fontSize: 20)),
      ],
    );
  }

  Widget _monthSelector(String month, DateTime today) {
    final firstOfMonth = DateTime(_selectedDay.year, _selectedDay.month);
    final firstOfCurrentMonth = DateTime(today.year, today.month);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: firstOfMonth.isAfter(firstOfCurrentMonth)
              ? () => _changeMonth(-1)
              : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text(
          month.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.text,
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
        IconButton(
          onPressed: () => _changeMonth(1),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _dateStrip(DateTime weekStart, DateTime today) {
    return Row(
      children: List.generate(7, (index) {
        final day = weekStart.add(Duration(days: index));
        final selected = _sameDay(day, _selectedDay);
        final disabled = day.isBefore(today) || day.weekday == DateTime.sunday;
        final dayAvailability =
            _weekAvailability[DateFormat('yyyy-MM-dd').format(day)];
        final unavailable = dayAvailability == false;
        final dayOpacity = disabled || unavailable
            ? 0.38
            : dayAvailability == true
            ? 1.0
            : 0.65;
        final weekday = DateFormat('EEE', 'es').format(day);
        return Expanded(
          child: GestureDetector(
            onTap: disabled ? null : () => _selectDay(day),
            child: Opacity(
              opacity: dayOpacity,
              child: Column(
                children: [
                  Text(
                    weekday.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      color: AppTheme.muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    width: 40,
                    height: 54,
                    decoration: BoxDecoration(
                      color: selected && !unavailable
                          ? AppTheme.button
                          : unavailable
                          ? AppTheme.text.withValues(alpha: 0.08)
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: selected
                          ? Border.all(
                              color: unavailable
                                  ? AppTheme.muted
                                  : AppTheme.heroPink,
                              width: 2,
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${day.day}',
                          style: TextStyle(
                            color: selected ? AppTheme.surface : AppTheme.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.heroPink
                                : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _timeGroup(String title, IconData icon, List<DateTime> times) {
    if (times.isEmpty) return const SizedBox.shrink();
    final sortedTimes = [...times]
      ..sort((first, second) {
        return first.compareTo(second);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: AppTheme.accent),
            const SizedBox(width: 7),
            Text(
              title,
              style: AppTheme.labelStyle.copyWith(
                color: AppTheme.text,
                fontSize: 10,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        GridView.builder(
          itemCount: sortedTimes.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 9,
            mainAxisSpacing: 8,
            mainAxisExtent: 42,
          ),
          itemBuilder: (context, index) {
            final time = sortedTimes[index];
            final selected =
                _selectedSlot != null && _sameTime(_selectedSlot!, time);
            final unavailable = _unavailableSlots.any(
              (slot) => _sameTime(slot, time),
            );
            return OutlinedButton(
              onPressed: unavailable
                  ? null
                  : () => setState(() => _selectedSlot = time),
              style: OutlinedButton.styleFrom(
                foregroundColor: unavailable
                    ? AppTheme.muted
                    : selected
                    ? AppTheme.surface
                    : AppTheme.text,
                backgroundColor: unavailable
                    ? AppTheme.text.withValues(alpha: 0.06)
                    : selected
                    ? AppTheme.button
                    : AppTheme.surface,
                disabledForegroundColor: AppTheme.disabled,
                side: BorderSide(
                  color: unavailable
                      ? AppTheme.muted.withValues(alpha: 0.4)
                      : selected
                      ? AppTheme.button
                      : AppTheme.softPink,
                ),
                shape: const StadiumBorder(),
                padding: EdgeInsets.zero,
              ),
              child: Text(
                DateFormat('HH:mm').format(time),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _specialistCard() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.softPink,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 27,
            backgroundColor: AppTheme.surface,
            backgroundImage: NetworkImage(
              'https://images.unsplash.com/photo-1580489944761-15a19d654956?auto=format&fit=crop&w=200&q=80',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ESPECIALISTA', style: AppTheme.labelStyle),
                const SizedBox(height: 3),
                Text(
                  'Anne Marie',
                  style: AppTheme.titleStyle.copyWith(fontSize: 17),
                ),
                const Text(
                  'Master Nail Artist',
                  style: TextStyle(color: AppTheme.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          const Icon(Icons.verified, color: AppTheme.accent, size: 21),
        ],
      ),
    );
  }

  Widget _errorCard() {
    return _buildErrorCard(message: _errorMessage!, onRetry: _loadSlots);
  }

  Widget _buildErrorCard({
    required String message,
    required VoidCallback onRetry,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.softPink,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_outlined, color: AppTheme.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppTheme.text, fontSize: 11),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
