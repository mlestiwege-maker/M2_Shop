// backend/routes/products.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import upload from '../middleware/uploadMiddleware.js';
import { createProduct, getProducts } from '../controllers/productController.js';

const router = Router();

// -------------------------------
// GET /api/products
// Fetch all products with optional category & search filters
// Returns products with full image URLs
// -------------------------------
router.get('/', async (req, res) => {
  try {
    const isDailyDeals = req.query.dailyDeals === 'true';
    const products = await getProducts(req); // fetch array from controller

    // Build full URL for each image
    const host = req.protocol + '://' + req.get('host');
    let productsWithFullUrl = products.map((p) => ({
      ...p._doc,
      imageUrl: p.imageUrl
        ? `${host}/uploads/${p.imageUrl}` // full URL for frontend
        : 'https://via.placeholder.com/150', // fallback image
    }));

    // Daily deals response shaping (mixed-category marketplace style)
    if (isDailyDeals) {
      // Keep all categories visible for variety; if a category is requested,
      // the earlier DB filter already narrowed the list.

      const endOfDay = new Date();
      endOfDay.setHours(23, 59, 59, 999);

      productsWithFullUrl = productsWithFullUrl
        .map((p) => {
          const seed = (p._id || p.name || 'deal').toString();
          const hash = [...seed].reduce(
            (acc, ch) => ((acc * 31) + ch.charCodeAt(0)) & 0x7fffffff,
            7,
          );

          const discountPercent = 10 + (hash % 36); // 10%..45%
          const originalPrice = Number(p.price) || 0;
          const discountedPrice = Number(
            (originalPrice * (1 - discountPercent / 100)).toFixed(2),
          );

          return {
            ...p,
            originalPrice,
            price: discountedPrice,
            discountPercent,
            isDeal: true,
            dealEndsAt: endOfDay.toISOString(),
          };
        })
        .sort((a, b) => (b.discountPercent || 0) - (a.discountPercent || 0));
    }

    res.json(productsWithFullUrl);
  } catch (err) {
    console.error('❌ Error fetching products:', err);
    res.status(500).json({ message: 'Server error' });
  }
});

// -------------------------------
// POST /api/products
// Create new product (requires auth + single image upload)
// -------------------------------
router.post('/', auth, upload.single('image'), async (req, res) => {
  try {
    await createProduct(req, res); // controller handles saving and response
  } catch (err) {
    console.error('❌ Error creating product:', err);
    res.status(500).json({ message: 'Server error' });
  }
});

export default router;
