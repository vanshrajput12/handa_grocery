import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class PaymentMethodsPage extends StatelessWidget {
  const PaymentMethodsPage({super.key});

  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const lightGreen = Color(0xFFEAF6ED);
  static const darkText = Color(0xFF25352A);
  static const orange = Color(0xFFE8730C);
  static const orangeSoft = Color(0xFFFFEFDD);
  static const orangeText = Color(0xFFC25E00);

  // To enable a method later, set available: true and handle it in checkout.
  static const List<_Method> _methods = [
    _Method(
      title: 'Cash on Delivery',
      subtitle: 'Pay when your order is delivered',
      icon: Icons.local_atm_rounded,
      available: true,
    ),
    _Method(
      title: 'UPI',
      subtitle: 'Google Pay, PhonePe, Paytm',
      icon: Icons.account_balance_wallet_outlined,
      available: false,
    ),
    _Method(
      title: 'Credit / Debit Card',
      subtitle: 'Visa, Mastercard, RuPay',
      icon: Icons.credit_card_rounded,
      available: false,
    ),
    _Method(
      title: 'Net Banking',
      subtitle: 'All major Indian banks',
      icon: Icons.account_balance_outlined,
      available: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final available = _methods.where((m) => m.available).toList();
    final soon = _methods.where((m) => !m.available).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
              children: [
                // Info banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: orangeSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded,
                          color: orangeText, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Online payments are not available yet. '
                              'Right now every order is paid with Cash on Delivery.',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            height: 1.5,
                            color: const Color(0xFF7A4A1E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                _sectionLabel('Available'),
                const SizedBox(height: 10),
                ...available.map(_methodCard),

                const SizedBox(height: 18),
                _sectionLabel('Coming soon'),
                const SizedBox(height: 10),
                ...soon.map(_methodCard),

                const SizedBox(height: 18),

                // How COD works
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFEDF3EE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'How Cash on Delivery works',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _step(1, 'Place your order at checkout'),
                      _step(2, 'We deliver it to your address'),
                      _step(3, 'Pay the exact amount in cash to the delivery person'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: darkText,
      ),
    );
  }

  Widget _methodCard(_Method m) {
    final bool on = m.available;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: on ? 1 : 0.6,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: on ? lightGreen : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: on ? green : const Color(0xFFE3E8E4),
              width: on ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: on ? Colors.white : const Color(0xFFF1F4F1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(m.icon,
                    color: on ? green : Colors.grey.shade600, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.title,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: darkText,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      m.subtitle,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (on)
                const Icon(Icons.check_circle_rounded, color: green, size: 26)
              else
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: orangeSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Coming soon',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: orange,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(int n, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: lightGreen,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$n',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: green,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                text,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  height: 1.4,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [deepGreen, green],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(34),
          bottomRight: Radius.circular(34),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Row(
            children: [
              Material(
                color: Colors.white,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(context),
                  child: const SizedBox(
                    height: 44,
                    width: 44,
                    child: Icon(Icons.arrow_back_ios_new_rounded,
                        size: 18, color: darkText),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payment Methods',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'How you pay for your orders',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.white70,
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
  }
}

class _Method {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool available;

  const _Method({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.available,
  });
}