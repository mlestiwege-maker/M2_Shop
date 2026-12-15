import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/product.dart';
import '../models/question.dart';
import '../models/review.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/shopping_behavior_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/category_product_image.dart';
import '../widgets/gradient_button.dart';
import '../widgets/product_card.dart';
import '../widgets/quantity_stepper.dart';
import '../widgets/rating_stars.dart';
import 'login_screen.dart';

/// Product detail: gallery, variants, specs, quantity, reviews, Q&A,
/// related products, share, sticky buy bar.
class ProductDetailScreen extends StatefulWidget {
  final Product product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _quantity = 1;
  late Product _product;
  List<Review> _reviews = const [];
  bool _reviewsLoaded = false;
  int _myRating = 5;
  final _reviewController = TextEditingController();
  bool _submittingReview = false;

  final PageController _pageController = PageController();
  int _currentImage = 0;
  Map<String, String> _selectedVariant = {};
  List<Product> _related = const [];

  List<ProductQuestion> _questions = const [];
  bool _questionsLoaded = false;
  final _questionController = TextEditingController();
  final Map<String, TextEditingController> _answerControllers = {};
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    _selectedVariant = {
      for (final group in widget.product.variants)
        if (group.options.isNotEmpty) group.name: group.options.first,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ShoppingBehaviorProvider>().markViewed(widget.product);
    });
    _refresh();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    _pageController.dispose();
    _questionController.dispose();
    for (final c in _answerControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!_product.id.startsWith('demo_')) {
      try {
        final fresh = await ApiService.instance.fetchProductById(_product.id);
        if (fresh != null && mounted) {
          setState(() {
            _product = fresh;
            // Keep any user selection that is still valid; default missing groups.
            for (final group in fresh.variants) {
              _selectedVariant.putIfAbsent(
                group.name,
                () => group.options.isNotEmpty ? group.options.first : '',
              );
              if (!_selectedVariant.containsKey(group.name) ||
                  (_selectedVariant[group.name] ?? '').isEmpty) {
                _selectedVariant[group.name] =
                    group.options.isNotEmpty ? group.options.first : '';
              }
            }
          });
        }
      } catch (_) {
        // keep the passed-in product snapshot
      }
      try {
        final related = await ApiService.instance
            .fetchProducts(category: _product.category);
        if (mounted) {
          setState(() => _related =
              related.where((p) => p.id != _product.id).take(10).toList());
        }
      } catch (_) {
        // Related products are best-effort.
      }
    }
    try {
      final reviews = await ApiService.instance.fetchReviews(_product.id);
      if (mounted) {
        setState(() {
          _reviews = reviews;
          _reviewsLoaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _reviewsLoaded = true);
    }
    await _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    try {
      final questions = await ApiService.instance.fetchQuestions(_product.id);
      if (mounted) {
        setState(() {
          _questions = questions;
          _questionsLoaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _questionsLoaded = true);
    }
  }

  Future<void> _submitReview() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
      return;
    }
    setState(() => _submittingReview = true);
    try {
      await ApiService.instance.submitReview(
        _product.id,
        _myRating,
        _reviewController.text.trim(),
        auth.token!,
      );
      _reviewController.clear();
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks — your review was published.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit review: $e')),
      );
    } finally {
      if (mounted) setState(() => _submittingReview = false);
    }
  }

  Future<void> _askQuestion() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
      return;
    }
    final text = _questionController.text.trim();
    if (text.isEmpty) return;
    setState(() => _asking = true);
    try {
      await ApiService.instance.askQuestion(_product.id, text, auth.token!);
      _questionController.clear();
      await _loadQuestions();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not post question: $e')),
      );
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  Future<void> _answerQuestion(String questionId) async {
    final auth = context.read<AuthProvider>();
    final controller = _answerControllers[questionId];
    final text = controller?.text.trim() ?? '';
    if (text.isEmpty || !auth.isAuthenticated) return;
    try {
      await ApiService.instance
          .answerQuestion(_product.id, questionId, text, auth.token!);
      controller?.clear();
      await _loadQuestions();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not post answer: $e')),
      );
    }
  }

  void _shareProduct() {
    SharePlus.instance.share(ShareParams(
      text:
          'Check out ${_product.name} (${_product.price.money}) on M2 Shop!\n${_product.description}',
      subject: _product.name,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final behavior = context.watch<ShoppingBehaviorProvider>();
    final auth = context.watch<AuthProvider>();
    final product = _product;
    final wishlisted = behavior.isWishlisted(product.id);
    final compared = behavior.isCompared(product.id);
    final soldOut = !product.inStock && !product.id.startsWith('demo_');
    final discount = product.effectiveDiscountPercent;
    final gallery = product.galleryImages;
    final canAnswer = auth.isSupplier || auth.isAdmin;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
        actions: [
          IconButton(
            tooltip: 'Share product',
            icon: const Icon(Icons.share_outlined),
            onPressed: _shareProduct,
          ),
          IconButton(
            tooltip: compared ? 'Remove from compare' : 'Add to compare',
            icon: Icon(
              compared ? Icons.balance_rounded : Icons.balance_outlined,
              color: compared ? AppColors.primaryLight : Colors.white,
            ),
            onPressed: () async {
              final ok = await behavior.toggleCompare(product);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    compared
                        ? '${product.name} removed from compare'
                        : ok
                            ? '${product.name} added to compare'
                            : 'Compare list is full (max 4 products)',
                  ),
                  duration: const Duration(milliseconds: 900),
                ),
              );
            },
          ),
          IconButton(
            tooltip: wishlisted ? 'Remove from wishlist' : 'Add to wishlist',
            icon: Icon(
              wishlisted ? Icons.favorite : Icons.favorite_border,
              color: wishlisted ? const Color(0xFFF472B6) : Colors.white,
            ),
            onPressed: () async {
              await behavior.toggleWishlist(product);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    wishlisted
                        ? '${product.name} removed from wishlist'
                        : '${product.name} added to wishlist',
                  ),
                  duration: const Duration(milliseconds: 900),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Hero(
                    tag: 'product-${product.id}',
                    child: Container(
                      color: AppColors.surface,
                      height: 340,
                      child: gallery.isEmpty
                          ? CategoryProductImage(
                              imageUrl: '',
                              category: product.category,
                              fit: BoxFit.cover,
                            )
                          : Stack(
                              children: [
                                PageView.builder(
                                  controller: _pageController,
                                  itemCount: gallery.length,
                                  onPageChanged: (i) =>
                                      setState(() => _currentImage = i),
                                  itemBuilder: (context, index) =>
                                      CategoryProductImage(
                                    imageUrl: gallery[index],
                                    category: product.category,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                if (gallery.length > 1)
                                  Positioned(
                                    bottom: 12,
                                    left: 0,
                                    right: 0,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: List.generate(
                                        gallery.length,
                                        (i) => Container(
                                          width: _currentImage == i ? 22 : 7,
                                          height: 7,
                                          margin:
                                              const EdgeInsets.symmetric(horizontal: 3),
                                          decoration: BoxDecoration(
                                            color: _currentImage == i
                                                ? Colors.white
                                                : Colors.white.withValues(alpha: 0.45),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                product.name,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            if (discount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: AppColors.gradientCta,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '-$discount%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            _metaChip(
                              Icons.star_rounded,
                              product.ratingCount > 0
                                  ? '${product.ratingAverage.toStringAsFixed(1)} · ${product.ratingCount} reviews'
                                  : 'No reviews yet',
                              valueColor: const Color(0xFFF59E0B),
                            ),
                            if (product.soldCount > 0)
                              _metaChip(Icons.storefront_rounded,
                                  '${product.soldCount} sold'),
                            _metaChip(
                              soldOut ? Icons.error_outline_rounded : Icons.check_circle_rounded,
                              soldOut
                                  ? 'Out of stock'
                                  : product.stock > 0 && product.stock <= 10
                                      ? 'Only ${product.stock} left'
                                      : 'In stock',
                              valueColor: soldOut ? AppColors.danger : AppColors.success,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              product.price.money,
                              style: const TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryLight,
                              ),
                            ),
                            if (product.hasDiscount) ...[
                              const SizedBox(width: 10),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  product.originalPrice!.money,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 16,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text('Description',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(
                          product.description.isEmpty
                              ? 'No description provided for this product yet.'
                              : product.description,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                        if (product.specifications.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          const Text('Specifications',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          ...product.specifications.entries
                              .map((e) => _specRow(e.key, e.value)),
                        ],
                        const SizedBox(height: 14),
                        _specRow('Category', product.category),
                        if (product.storeName != null)
                          _specRow('Sold by', product.storeName!)
                        else if (product.sellerName != null)
                          _specRow('Sold by', product.sellerName!),
                        _specRow(
                          'Availability',
                          soldOut ? 'Out of stock' : '${product.stock} available',
                        ),
                        if (product.variants.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          ...product.variants.map((group) => Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(group.name,
                                        style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: group.options.map((option) {
                                        final selected =
                                            _selectedVariant[group.name] == option;
                                        return ChoiceChip(
                                          label: Text(option),
                                          selected: selected,
                                          onSelected: (_) => setState(() =>
                                              _selectedVariant[group.name] = option),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              )),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Text('Quantity',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                            const Spacer(),
                            QuantityStepper(
                              quantity: _quantity,
                              max: product.stock > 0 ? product.stock : 1,
                              onChanged: (v) => setState(() => _quantity = v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        const Text('Reviews',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        if (!_reviewsLoaded)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: CircularProgressIndicator(
                                  color: AppColors.primaryLight),
                            ),
                          )
                        else if (_reviews.isEmpty)
                          const Text(
                            'No reviews yet — be the first to share your experience.',
                            style: TextStyle(color: AppColors.textSecondary),
                          )
                        else
                          ..._reviews.map(_reviewTile),
                        const SizedBox(height: 20),
                        if (!product.id.startsWith('demo_')) ...[
                          const Text('Write a review',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          RatingStars(
                            rating: _myRating.toDouble(),
                            size: 28,
                            onRatingSelected: (v) => setState(() => _myRating = v),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _reviewController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText: 'Share your experience with this product...',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton(
                              onPressed: _submittingReview ? null : _submitReview,
                              child: Text(auth.isAuthenticated
                                  ? 'Post review'
                                  : 'Sign in to review'),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        const Text('Questions & Answers',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        if (!_questionsLoaded)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Center(
                              child: CircularProgressIndicator(
                                  color: AppColors.primaryLight),
                            ),
                          )
                        else if (_questions.isEmpty)
                          const Text(
                            'No questions yet. Ask the seller anything about this product.',
                            style: TextStyle(color: AppColors.textSecondary),
                          )
                        else
                          ..._questions.map((q) => _questionTile(q, canAnswer)),
                        if (!product.id.startsWith('demo_')) ...[
                          const SizedBox(height: 14),
                          TextField(
                            controller: _questionController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              hintText: 'Ask a question about this product...',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton(
                              onPressed: _asking ? null : _askQuestion,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primaryLight,
                                side: const BorderSide(color: AppColors.primary),
                              ),
                              child: Text(auth.isAuthenticated
                                  ? 'Ask question'
                                  : 'Sign in to ask'),
                            ),
                          ),
                        ],
                        if (_related.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          const Text('Related products',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 238,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _related.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) => SizedBox(
                                width: 160,
                                child: ProductCard(
                                  product: _related[index],
                                  compact: true,
                                  onTap: () => Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ProductDetailScreen(
                                          product: _related[index]),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Total price',
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 12)),
                      Text(
                        (product.price * _quantity).money,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: GradientButton(
                      label: soldOut ? 'Out of stock' : 'Add to Cart',
                      icon: Icons.shopping_bag_rounded,
                      onPressed: soldOut
                          ? null
                          : () {
                              cart.addItem(product,
                                  quantity: _quantity,
                                  variant: Map<String, String>.from(
                                      _selectedVariant));
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        '${product.name} ×$_quantity added to cart'),
                                    action: SnackBarAction(
                                      label: 'View cart',
                                      textColor: AppColors.primaryLight,
                                      onPressed: () => Navigator.pushNamed(
                                          context, '/cart'),
                                    ),
                                  ),
                                );
                            },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaChip(IconData icon, String label, {Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: valueColor ?? AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _specRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(label,
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _reviewTile(Review review) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary.withValues(alpha: 0.25),
                child: Text(
                  review.userName.isNotEmpty ? review.userName[0].toUpperCase() : '?',
                  style: const TextStyle(
                      color: AppColors.primaryLight, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(review.userName,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              RatingStars(rating: review.rating, size: 14),
            ],
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(review.comment,
                style: const TextStyle(color: AppColors.textSecondary, height: 1.45)),
          ],
        ],
      ),
    );
  }

  Widget _questionTile(ProductQuestion question, bool canAnswer) {
    final controller = _answerControllers.putIfAbsent(
        question.id, () => TextEditingController());
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Q: ${question.question}',
              style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4)),
          Text('asked by ${question.userName}',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 8),
          if (question.isAnswered)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('A: ${question.answer}',
                  style: const TextStyle(color: Colors.white70, height: 1.45)),
            )
          else if (canAnswer) ...[
            TextField(
              controller: controller,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Write an answer...',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: () => _answerQuestion(question.id),
                child: const Text('Post answer'),
              ),
            ),
          ] else
            const Text('Awaiting seller answer',
                style: TextStyle(color: AppColors.textSecondary, fontStyle: FontStyle.italic)),
        ],
      ),
    );
  }
}
