import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../services/auth_service.dart';

class PaymentDialog extends StatefulWidget {
  final VoidCallback? onSuccess;
  final String? customMessage;

  const PaymentDialog({super.key, this.onSuccess, this.customMessage});

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onSuccess,
    String? customMessage,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaymentDialog(
        onSuccess: onSuccess,
        customMessage: customMessage,
      ),
    );
  }

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  static const String _proProductId = 'wireman_pro_yearly_699';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  ProductDetails? _productDetails;
  bool _storeAvailable = false;
  bool _loadingProduct = true;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _purchaseSubscription = _iap.purchaseStream.listen(
      _onPurchaseUpdated,
      onDone: () => _purchaseSubscription?.cancel(),
      onError: (Object error) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _errorMessage = 'Billing stream error: ${error.toString()}';
          });
        }
      },
    );
    _loadStoreProduct();
  }

  @override
  void dispose() {
    _purchaseSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadStoreProduct() async {
    try {
      final available = await _iap.isAvailable();
      ProductDetails? found;
      if (available) {
        final response = await _iap.queryProductDetails({_proProductId});
        if (response.productDetails.isNotEmpty) {
          found = response.productDetails.first;
        }
      }
      if (mounted) {
        setState(() {
          _storeAvailable = available;
          _productDetails = found;
          _loadingProduct = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _storeAvailable = false;
          _loadingProduct = false;
        });
      }
    }
  }

  Future<void> _handlePayment() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      if (!_storeAvailable) {
        final available = await _iap.isAvailable();
        _storeAvailable = available;
      }

      if (!_storeAvailable) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _errorMessage = 'Google Play Billing is not available on this device.';
          });
        }
        return;
      }

      if (_productDetails == null) {
        final response = await _iap.queryProductDetails({_proProductId});
        if (response.productDetails.isNotEmpty) {
          _productDetails = response.productDetails.first;
        }
      }

      if (_productDetails == null) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _errorMessage =
                'Plan "$_proProductId" is not yet configured in Google Play Console.';
          });
        }
        return;
      }

      final purchaseParam = PurchaseParam(productDetails: _productDetails!);
      final started = await _iap.buyNonConsumable(purchaseParam: purchaseParam);
      if (!started && mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Could not launch Google Play checkout. Please try again.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _restorePurchases() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    try {
      await _iap.restorePurchases();
      // Wait briefly; if no restored event arrives, stop spinner.
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted && _isProcessing) {
          setState(() => _isProcessing = false);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Could not restore purchases: ${e.toString()}';
        });
      }
    }
  }

  Future<void> _onPurchaseUpdated(List<PurchaseDetails> purchaseDetailsList) async {
    for (final details in purchaseDetailsList) {
      if (details.status == PurchaseStatus.pending) {
        if (mounted) {
          setState(() {
            _isProcessing = true;
            _errorMessage = null;
          });
        }
      } else if (details.status == PurchaseStatus.canceled) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _errorMessage = 'Payment was cancelled.';
          });
        }
      } else if (details.status == PurchaseStatus.error) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _errorMessage =
                details.error?.message ?? 'Google Play payment failed. Please try again.';
          });
        }
      } else if (details.status == PurchaseStatus.purchased ||
          details.status == PurchaseStatus.restored) {
        try {
          await AuthService.verifyPurchase(
            paymentId: details.purchaseID,
            purchaseToken: details.verificationData.serverVerificationData,
            productId: details.productID,
            amount: 699,
          );

          if (details.pendingCompletePurchase) {
            await _iap.completePurchase(details);
          }

          if (mounted) {
            Navigator.pop(context);
            _showSuccessDialog();
            widget.onSuccess?.call();
          }
        } catch (e) {
          if (mounted) {
            setState(() {
              _isProcessing = false;
              _errorMessage = e.toString();
            });
          }
        }
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 48),
            ),
            const SizedBox(height: 16),
            const Text(
              'Wireman Pro Activated!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your annual subscription is now live. You can register unlimited houses across all zones!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D47A1),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                minimumSize: const Size(double.infinity, 44),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Start Registering Houses'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Header Icon & Close
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F3A78), Color(0xFF2563EB)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 24),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                  onPressed: _isProcessing ? null : () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 14),

            const Text(
              'Upgrade to Wireman Pro',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 4),
            Text(
              widget.customMessage ??
                  'Free tier includes up to 10 houses & 3 zones. Upgrade to Wireman Pro for unlimited access.',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.4),
            ),
            const SizedBox(height: 16),

            // Price Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F3A78), Color(0xFF1E3A8A)],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F3A78).withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Today Only Special Offer Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt_rounded, size: 14, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          'TODAY ONLY • SPECIAL OFFER',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'ANNUAL WIREMAN SUBSCRIPTION',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1, color: Color(0xFF93C5FD)),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      // Cut price 899
                      Text(
                        '₹899',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.6),
                          decoration: TextDecoration.lineThrough,
                          decorationColor: const Color(0xFFF87171),
                          decorationThickness: 2.2,
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Offer price (dynamic from Play Store if loaded, else ₹699)
                      Text(
                        _productDetails?.price ?? '₹699',
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        '/ Year',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFFBFDBFE),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Save ₹200 (22% OFF) • Just ₹58 / month',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Feature Checklist
            _buildFeatureRow(Icons.all_inclusive_rounded, 'Unlimited EB House registrations (Free: 10)'),
            _buildFeatureRow(Icons.layers_rounded, 'Unlimited Zones & Sectors (Free: 3)'),
            _buildFeatureRow(Icons.navigation_rounded, 'Turn-by-turn Google Maps navigation'),
            _buildFeatureRow(Icons.cloud_sync_rounded, 'Multi-device sync across all wiremen'),
            _buildFeatureRow(Icons.security_rounded, 'Lifetime cloud backup with zone directory'),

            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
              ),
            ],

            const SizedBox(height: 20),

            // Direct Payment Action Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0D47A1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 2,
                ),
                onPressed: (_isProcessing || _loadingProduct) ? null : _handlePayment,
                child: (_isProcessing || _loadingProduct)
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _loadingProduct ? 'Loading Google Play...' : 'Processing Payment...',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.payment_rounded, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Pay via Google Play (${_productDetails?.price ?? "₹699"})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: _isProcessing ? null : _restorePurchases,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Restore Previous Purchase',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1565C0)),
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Center(
              child: Text(
                '🔒 Secured via Google Play Billing',
                style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.5),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, color: Color(0xFF10B981), size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }
}
