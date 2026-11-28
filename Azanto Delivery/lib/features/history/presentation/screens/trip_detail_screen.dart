import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/error/result.dart';
import '../../../orders/data/models/delivery_order.dart';
import '../../../orders/data/orders_repository.dart';

/// A dedicated, receipt-styled detail view for a single Trip History entry
/// (Completed / Pending / Cancelled). Deliberately distinct from
/// [OrderDetailScreen], which models the *live* delivery progress of the
/// one active order — this screen has no timeline, since a historical trip
/// has nothing left to progress through.
class TripDetailScreen extends ConsumerStatefulWidget {
  const TripDetailScreen({super.key, required this.trip});

  /// The raw trip-summary map handed over from the Trip History list, used
  /// for an instant paint while the full order is fetched in the background.
  final Map<String, dynamic> trip;

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  DeliveryOrder? _order;
  bool _loading = true;

  num _f(String key1, [String? key2, String? key3]) {
    final t = widget.trip;
    final v = t[key1] ?? (key2 != null ? t[key2] : null) ?? (key3 != null ? t[key3] : null);
    if (v is num) return v;
    return num.tryParse(v?.toString() ?? '') ?? 0;
  }

  /// A taxi ride or bike parcel, folded into the trip shape by the History
  /// list. It has no food order behind it, so no restaurant and no bill.
  bool get _isRide => widget.trip['_isRide'] == true;

  /// A bonus / incentive credit listed among the trips.
  bool get _isBonus =>
      _s('type').toLowerCase() == 'bonus' || _s('category').toLowerCase() == 'bonus';

  bool get _isParcel {
    final kind = _s('serviceType').toLowerCase();
    return kind == 'parcel' || kind == 'delivery';
  }

  /// "12 Nov 2026 · 06:35 PM" in the phone's timezone. The raw `date` is an
  /// ISO timestamp and was shown as-is.
  String get _dateLine {
    final iso = _s('date', 'deliveredAt', 'createdAt');
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return _time;
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} · '
        '${hour.toString().padLeft(2, '0')}:$minute ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  /// Items from the history summary, for when the full order cannot be read.
  List<OrderItem> get _summaryItems {
    final raw = widget.trip['items'] ?? widget.trip['orderItems'];
    if (raw is! List) return const [];
    final out = <OrderItem>[];
    for (final e in raw) {
      if (e is Map) {
        try {
          out.add(OrderItem.fromJson(Map<String, dynamic>.from(e)));
        } catch (_) {}
      }
    }
    return out;
  }

  String? get _summaryPaymentLabel {
    final method = _s('paymentMethod').toLowerCase();
    if (method.isEmpty) return null;
    if (method == 'cash' || method == 'cod') {
      final collected = _f('codCollectedAmount');
      return collected > 0
          ? 'Cash · Collected ₹${collected.toStringAsFixed(0)}'
          : 'Cash on Delivery';
    }
    return 'Paid Online';
  }

  String _s(String key1, [String? key2, String? key3]) {
    final t = widget.trip;
    final v = t[key1] ?? (key2 != null ? t[key2] : null) ?? (key3 != null ? t[key3] : null);
    return v?.toString() ?? '';
  }

  String get _status => _s('status');
  String get _restaurantName => _s('restaurantName', 'restaurant').isEmpty
      ? 'Restaurant'
      : _s('restaurantName', 'restaurant');
  num get _earning => _f('deliveryEarning', 'earningAmount', 'amount');
  num get _total => _f('totalAmount', 'orderTotal');
  String get _displayOrderId => _s('orderId', 'id', '_id');
  String get _time => _s('time');

  /// The Mongo `_id` (not the human-readable order code) is what
  /// `GET /orders/:id` expects — prefer it over `orderId` for the fetch.
  String get _fetchId => _s('_id', 'id', 'orderId');

  @override
  void initState() {
    super.initState();
    _loadFullOrder();
  }

  Future<void> _loadFullOrder() async {
    // Rides and bonuses are not food orders: the orders endpoint would only
    // answer with an error for their ids.
    if (_fetchId.isEmpty || _isRide || _isBonus) {
      setState(() => _loading = false);
      return;
    }
    final result = await ref.read(ordersRepositoryProvider).getOrderDetails(_fetchId);
    if (!mounted) return;
    result.when(
      success: (order) => setState(() {
        _order = order;
        _loading = false;
      }),
      // Historical trip couldn't be re-fetched (e.g. endpoint scoped to
      // active orders only) — fall back to whatever the summary map has.
      failure: (_) => setState(() => _loading = false),
    );
  }

  Future<void> _dial(String phone) async {
    if (phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  _StatusTheme get _statusTheme {
    final s = _status.toLowerCase();
    if (_isBonus) {
      return const _StatusTheme(
        color: Color(0xFFE00364),
        darkColor: Color(0xFF9C0F4B),
        icon: Icons.card_giftcard_rounded,
        label: 'Bonus Credited',
      );
    }
    // Ride statuses arrive as COMPLETED / CANCELLED_BY_*, food ones as
    // Completed / Cancelled / delivered.
    if (s.contains('cancel') || s.contains('reject') || s.contains('expired')) {
      return const _StatusTheme(
        color: Color(0xFFE5484D),
        darkColor: Color(0xFFAD1F24),
        icon: Icons.cancel_rounded,
        label: 'Cancelled',
      );
    }
    if (s == 'completed' || s == 'delivered' || s == 'paid') {
      return _StatusTheme(
        color: const Color(0xFF1EBE5D),
        darkColor: const Color(0xFF0E8A40),
        icon: Icons.check_circle_rounded,
        label: _isRide ? 'Completed' : 'Delivered',
      );
    }
    return const _StatusTheme(
      color: Color(0xFFFF9F43),
      darkColor: Color(0xFFC96F0F),
      icon: Icons.schedule_rounded,
      label: 'In progress',
    );
  }

  /// The rider's full payout for a food trip. The summary's figure includes
  /// surge and incentive; the order's `riderEarning` can be only the base.
  double _foodEarning(DeliveryOrder? order) {
    final summary = _earning.toDouble();
    if (summary > 0) return summary;
    return order?.riderEarning ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : const Color(0xFF1E1E1E);
    final subTextColor = isDarkMode ? Colors.grey[400]! : Colors.grey[600]!;
    final scaffoldColor = theme.scaffoldBackgroundColor;
    final st = _statusTheme;
    final order = _order;

    return Scaffold(
      backgroundColor: scaffoldColor,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8.h, bottom: 44.h),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [st.color, st.darkColor],
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8.w),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () => context.pop(),
                        ),
                        Text(
                          'TRIP RECEIPT',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontWeight: FontWeight.w800,
                            fontSize: 13.sp,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Container(
                    width: 68.w,
                    height: 68.w,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: Icon(st.icon, color: st.color, size: 38.sp),
                  ),
                  SizedBox(height: 14.h),
                  Text(
                    st.label,
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20.sp),
                  ),
                  SizedBox(height: 4.h),
                  if (_dateLine.isNotEmpty)
                    Text(
                      _dateLine,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.sp),
                    ),
                  SizedBox(height: 10.h),
                  if (_displayOrderId.isNotEmpty)
                    Container(
                      constraints: BoxConstraints(maxWidth: 280.w),
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        '#$_displayOrderId',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.sp),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: Offset(0, -28.h),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Center(
                  child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                  children: [
                    if (_isRide)
                      ..._rideBody(theme, textColor, subTextColor, st.color)
                    else if (_isBonus)
                      _EarningBox(
                        accentColor: st.color,
                        earning: _earning.toDouble(),
                        caption: _restaurantName,
                      )
                    else ...[
                    _ReceiptTicket(
                      scaffoldColor: scaffoldColor,
                      surfaceColor: theme.colorScheme.surface,
                      textColor: textColor,
                      subTextColor: subTextColor,
                      accentColor: st.color,
                      restaurantName: order?.restaurant.name.isNotEmpty == true
                          ? order!.restaurant.name
                          : _restaurantName,
                      restaurantAddress: order?.restaurant.address ?? '',
                      restaurantPhone: order?.restaurant.phone,
                      onCallRestaurant: order?.restaurant.phone != null && order!.restaurant.phone!.isNotEmpty
                          ? () => _dial(order.restaurant.phone!)
                          : null,
                      items: (order != null && order.items.isNotEmpty)
                          ? order.items
                          : _summaryItems,
                      total: (order != null && order.total > 0)
                          ? order.total
                          : _total.toDouble(),
                      earning: _foodEarning(order),
                      paymentLabel: order != null && order.paymentMethod.isNotEmpty
                          ? (order.isCashOnDelivery
                              ? (order.isPaid ? 'Cash · Collected' : 'Cash on Delivery')
                              : (order.isPaid ? 'Paid Online' : 'Payment Pending'))
                          : _summaryPaymentLabel,
                    ),
                    if (_payoutParts.isNotEmpty) ...[
                      SizedBox(height: 16.h),
                      _InfoCard(
                        theme: theme,
                        title: 'Earning breakdown',
                        icon: Icons.account_balance_wallet_rounded,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        children: [
                          for (final part in _payoutParts)
                            _amountLine(part.$1, part.$2, textColor, subTextColor),
                        ],
                      ),
                    ],
                    if (_loading) ...[
                      SizedBox(height: 16.h),
                      _LoadingMoreCard(theme: theme, subTextColor: subTextColor),
                    ],
                    if (order != null && (order.customerName.isNotEmpty || order.deliveryAddress.fullAddress.isNotEmpty)) ...[
                      SizedBox(height: 16.h),
                      _InfoCard(
                        theme: theme,
                        title: 'Customer',
                        icon: Icons.person_rounded,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        children: [
                          if (order.customerName.isNotEmpty)
                            _iconLine(Icons.person_outline, order.customerName, textColor, subTextColor, bold: true),
                          if (order.deliveryAddress.fullAddress.isNotEmpty)
                            _iconLine(Icons.place_outlined, order.deliveryAddress.fullAddress, textColor, subTextColor),
                          if (order.customerPhone.isNotEmpty)
                            _iconLine(
                              Icons.call_outlined,
                              order.customerPhone,
                              theme.primaryColor,
                              subTextColor,
                              onTap: () => _dial(order.customerPhone),
                            ),
                          if (order.deliveryInstructions != null && order.deliveryInstructions!.isNotEmpty)
                            _iconLine(Icons.note_outlined, order.deliveryInstructions!, textColor, subTextColor),
                        ],
                      ),
                    ],
                    if (order != null && (order.tripDistanceKm != null || order.tripDurationMins != null || order.pickupDistanceKm != null)) ...[
                      SizedBox(height: 16.h),
                      _InfoCard(
                        theme: theme,
                        title: 'Trip Stats',
                        icon: Icons.route_rounded,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              if (order.pickupDistanceKm != null && order.pickupDistanceKm! > 0)
                                _statColumn('Pickup', '${order.pickupDistanceKm!.toStringAsFixed(1)} km', textColor, subTextColor),
                              if (order.tripDistanceKm != null && order.tripDistanceKm! > 0)
                                _statColumn('Trip Distance', '${order.tripDistanceKm!.toStringAsFixed(1)} km', textColor, subTextColor),
                              if (order.tripDurationMins != null && order.tripDurationMins! > 0)
                                _statColumn('Duration', '${order.tripDurationMins!.toStringAsFixed(0)} min', textColor, subTextColor),
                            ],
                          ),
                        ],
                      ),
                    ],
                    ],
                    SizedBox(height: 32.h),
                  ],
                  ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconLine(IconData icon, String text, Color color, Color subTextColor, {bool bold = false, VoidCallback? onTap}) {
    final row = Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15.sp, color: bold ? color : subTextColor),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.sp,
                color: color,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                decoration: onTap != null ? TextDecoration.underline : null,
              ),
            ),
          ),
        ],
      ),
    );
    return onTap != null ? GestureDetector(onTap: onTap, child: row) : row;
  }

  /// Base, delivery-fee share, surge and incentive, for the parts that are set.
  List<(String, double)> get _payoutParts => [
        ('Base pay', _f('riderBasePay').toDouble()),
        ('Delivery fee share', _f('riderDeliveryFeeShare').toDouble()),
        ('Surge', _f('riderSurgePay').toDouble()),
        ('Incentive', _f('riderIncentivePay').toDouble()),
      ].where((p) => p.$2 > 0).toList();

  Widget _amountLine(String label, double amount, Color textColor, Color subTextColor) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 13.sp, color: subTextColor)),
          ),
          Text(
            '₹${amount.toStringAsFixed(amount % 1 == 0 ? 0 : 2)}',
            style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: textColor),
          ),
        ],
      ),
    );
  }

  /// A ride or parcel: where it went and what it paid. There is no
  /// restaurant or bill behind it.
  List<Widget> _rideBody(ThemeData theme, Color textColor, Color subTextColor, Color accent) {
    final pickup = _s('pickupAddress');
    final drop = _s('dropAddress');
    final fare = _total.toDouble();
    return [
      _InfoCard(
        theme: theme,
        title: _isParcel ? 'Parcel route' : 'Ride route',
        icon: _isParcel ? Icons.inventory_2_rounded : Icons.local_taxi_rounded,
        textColor: textColor,
        subTextColor: subTextColor,
        children: [
          _iconLine(Icons.radio_button_checked, pickup.isEmpty ? 'Pickup location' : pickup,
              textColor, subTextColor, bold: true),
          Padding(
            padding: EdgeInsets.only(left: 7.w),
            child: Container(width: 1.5, height: 14.h, color: subTextColor.withValues(alpha: 0.4)),
          ),
          _iconLine(Icons.location_on_rounded, drop.isEmpty ? 'Drop location' : drop,
              textColor, subTextColor, bold: true),
        ],
      ),
      if (fare > 0) ...[
        SizedBox(height: 16.h),
        _InfoCard(
          theme: theme,
          title: 'Fare',
          icon: Icons.receipt_long_rounded,
          textColor: textColor,
          subTextColor: subTextColor,
          children: [
            _amountLine('Customer fare', fare, textColor, subTextColor),
            if (_earning > 0 && _earning < fare)
              _amountLine('Commission', fare - _earning.toDouble(), textColor, subTextColor),
          ],
        ),
      ],
      SizedBox(height: 16.h),
      _EarningBox(accentColor: accent, earning: _earning.toDouble()),
    ];
  }

  Widget _statColumn(String label, String value, Color textColor, Color subTextColor) {
    // Flexible: three of these share one Row, which a narrow phone at large
    // text cannot fit side by side.
    return Flexible(
      child: Column(
        children: [
          Text(value, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: textColor)),
          SizedBox(height: 2.h),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.sp, color: subTextColor)),
        ],
      ),
    );
  }
}

class _EarningBox extends StatelessWidget {
  const _EarningBox({required this.accentColor, required this.earning, this.caption});
  final Color accentColor;
  final double earning;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 18.h, horizontal: 16.w),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            'YOUR EARNING',
            style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold, color: accentColor, letterSpacing: 1.2),
          ),
          SizedBox(height: 4.h),
          Text(
            '+₹${earning.toStringAsFixed(earning % 1 == 0 ? 0 : 2)}',
            style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.w900, color: accentColor),
          ),
          if (caption != null && caption!.isNotEmpty) ...[
            SizedBox(height: 6.h),
            Text(
              caption!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusTheme {
  const _StatusTheme({required this.color, required this.darkColor, required this.icon, required this.label});
  final Color color;
  final Color darkColor;
  final IconData icon;
  final String label;
}

/// The receipt-look card: a rounded ticket with punch-hole notches cut into
/// its sides at the divider between the item list and the price summary,
/// like a real till receipt torn off a roll.
class _ReceiptTicket extends StatelessWidget {
  const _ReceiptTicket({
    required this.scaffoldColor,
    required this.surfaceColor,
    required this.textColor,
    required this.subTextColor,
    required this.accentColor,
    required this.restaurantName,
    required this.restaurantAddress,
    required this.restaurantPhone,
    required this.onCallRestaurant,
    required this.items,
    required this.total,
    required this.earning,
    required this.paymentLabel,
  });

  final Color scaffoldColor;
  final Color surfaceColor;
  final Color textColor;
  final Color subTextColor;
  final Color accentColor;
  final String restaurantName;
  final String restaurantAddress;
  final String? restaurantPhone;
  final VoidCallback? onCallRestaurant;
  final List<OrderItem> items;
  final double total;
  final double earning;
  final String? paymentLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      padding: EdgeInsets.all(20.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.storefront_rounded, color: accentColor, size: 20.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      restaurantName,
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.sp, color: textColor),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (restaurantAddress.isNotEmpty)
                      Text(
                        restaurantAddress,
                        style: TextStyle(fontSize: 11.sp, color: subTextColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (onCallRestaurant != null)
                IconButton(
                  onPressed: onCallRestaurant,
                  icon: Icon(Icons.call_rounded, color: accentColor, size: 20.sp),
                ),
            ],
          ),
          SizedBox(height: 16.h),
          _Notched(scaffoldColor: scaffoldColor),
          SizedBox(height: 16.h),
          if (items.isNotEmpty)
            ...items.map(
              (item) => Padding(
                padding: EdgeInsets.symmetric(vertical: 5.h),
                child: Row(
                  children: [
                    Icon(
                      item.isVeg ? Icons.circle_outlined : Icons.change_history_outlined,
                      size: 12.sp,
                      color: item.isVeg ? Colors.green : Colors.red,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        '${item.quantity} x ${item.name}',
                        style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600, color: textColor),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '₹${(item.price * item.quantity).toStringAsFixed(0)}',
                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: textColor),
                    ),
                  ],
                ),
              ),
            )
          else
            Text(
              'Itemized bill unavailable for this trip',
              style: TextStyle(fontSize: 12.sp, color: subTextColor, fontStyle: FontStyle.italic),
            ),
          SizedBox(height: 12.h),
          _DashedLine(color: subTextColor.withOpacity(0.4)),
          SizedBox(height: 12.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text('Order Total', style: TextStyle(fontSize: 13.sp, color: subTextColor, fontWeight: FontWeight.w600)),
              ),
              Text(
                '₹${total.toStringAsFixed(0)}',
                style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w900, color: textColor),
              ),
            ],
          ),
          if (paymentLabel != null) ...[
            SizedBox(height: 6.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Payment', style: TextStyle(fontSize: 12.sp, color: subTextColor)),
                SizedBox(width: 8.w),
                Flexible(
                  child: Text(
                    paymentLabel!,
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: subTextColor),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 16.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 14.h),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Column(
              children: [
                Text(
                  'YOUR EARNING',
                  style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold, color: accentColor, letterSpacing: 1.2),
                ),
                SizedBox(height: 4.h),
                Text(
                  '+₹${earning.toStringAsFixed(0)}',
                  style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w900, color: accentColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Two half-circle "punch holes" on the ticket's left/right edges, painted
/// in the scaffold color so they read as cutouts, plus the dashed tear-line
/// between them.
class _Notched extends StatelessWidget {
  const _Notched({required this.scaffoldColor});
  final Color scaffoldColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14.h,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.center,
            child: _DashedLine(color: Colors.grey.withOpacity(0.4)),
          ),
          Positioned(
            left: -20.r,
            child: _Circle(size: 20.r, color: scaffoldColor),
          ),
          Positioned(
            right: -20.r,
            child: _Circle(size: 20.r, color: scaffoldColor),
          ),
        ],
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dashWidth = 6.0;
        const dashGap = 4.0;
        final count = (constraints.maxWidth / (dashWidth + dashGap)).floor();
        return Row(
          children: List.generate(
            count,
            (_) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: dashGap / 2),
              child: Container(width: dashWidth, height: 1.5, color: color),
            ),
          ),
        );
      },
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.theme,
    required this.title,
    required this.icon,
    required this.textColor,
    required this.subTextColor,
    required this.children,
  });

  final ThemeData theme;
  final String title;
  final IconData icon;
  final Color textColor;
  final Color subTextColor;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16.sp, color: theme.primaryColor),
              SizedBox(width: 8.w),
              Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.sp, color: textColor)),
            ],
          ),
          SizedBox(height: 10.h),
          ...children,
        ],
      ),
    );
  }
}

class _LoadingMoreCard extends StatelessWidget {
  const _LoadingMoreCard({required this.theme, required this.subTextColor});
  final ThemeData theme;
  final Color subTextColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 16.h),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16.w,
            height: 16.w,
            child: CircularProgressIndicator(strokeWidth: 2, color: theme.primaryColor),
          ),
          SizedBox(width: 10.w),
          Text('Loading full trip details…', style: TextStyle(fontSize: 12.sp, color: subTextColor)),
        ],
      ),
    );
  }
}
