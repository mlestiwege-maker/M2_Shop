// backend/controllers/productController.js
import mongoose from 'mongoose';
import Product, { serializeProduct } from '../models/productModel.js';
import Store from '../models/storeModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { parsePagination, escapeRegExp, cleanString, cleanPrice, cleanQuantity } from '../utils/validate.js';

const hostOf = (req) => `${req.protocol}://${req.get('host')}`;

function assertCanManage(req, product) {
  if (req.user.role === 'admin') return;
  if (!product.seller || String(product.seller) !== String(req.user.id)) {
    throw new HttpError(403, 'You can only manage your own products');
  }
}

/** Accept either a parsed JSON value or a JSON string (multipart forms). */
function parseJsonField(value) {
  if (value == null || value === '') return undefined;
  if (typeof value === 'string') {
    try { return JSON.parse(value); } catch { return undefined; }
  }
  return value;
}

function readGalleryFields(body, out) {
  const images = parseJsonField(body.images);
  if (Array.isArray(images)) {
    out.images = images
      .filter((v) => typeof v === 'string' && v.trim())
      .map((v) => v.trim().slice(0, 500))
      .slice(0, 10);
  } else if (typeof body.images === 'string' && body.images.trim()) {
    out.images = body.images.split(',').map((v) => v.trim()).filter(Boolean).slice(0, 10);
  }

  const specs = parseJsonField(body.specifications);
  if (specs && typeof specs === 'object' && !Array.isArray(specs)) {
    const cleaned = {};
    for (const [k, v] of Object.entries(specs).slice(0, 30)) {
      if (typeof k === 'string' && k.trim() && v != null) {
        cleaned[k.trim().slice(0, 60)] = String(v).slice(0, 300);
      }
    }
    out.specifications = cleaned;
  }

  const variants = parseJsonField(body.variants);
  if (Array.isArray(variants)) {
    const cleaned = [];
    for (const group of variants.slice(0, 5)) {
      const name = cleanString(group?.name, { max: 40 });
      const options = Array.isArray(group?.options)
        ? group.options.filter((o) => typeof o === 'string' && o.trim()).map((o) => o.trim().slice(0, 60)).slice(0, 20)
        : [];
      if (name && options.length) cleaned.push({ name, options });
    }
    out.variants = cleaned;
  }
  return out;
}

function readProductFields(body, { partial = false } = {}) {
  const out = {};
  if (!partial || body.name !== undefined) {
    out.name = cleanString(body.name, { max: 150, required: !partial });
    if (!partial && !out.name) throw new HttpError(400, 'Product name is required');
    if (partial && body.name !== undefined && !out.name) throw new HttpError(400, 'Product name cannot be empty');
  }
  if (!partial || body.price !== undefined) {
    out.price = cleanPrice(body.price);
    if (out.price == null) throw new HttpError(400, 'A valid non-negative price is required');
  }
  if (body.originalPrice !== undefined && body.originalPrice !== null && body.originalPrice !== '') {
    out.originalPrice = cleanPrice(body.originalPrice);
    if (out.originalPrice == null) throw new HttpError(400, 'Original price must be a valid number');
  }
  if (!partial || body.category !== undefined) {
    out.category = cleanString(body.category, { max: 60, required: !partial }) || (partial ? undefined : null);
    if (!partial && !out.category) throw new HttpError(400, 'Category is required');
  }
  if (body.description !== undefined) out.description = cleanString(body.description, { max: 5000 });
  readGalleryFields(body, out);
  if (body.stock !== undefined) {
    out.stock = cleanQuantity(body.stock, { min: 0, max: 1000000 });
    if (out.stock == null) throw new HttpError(400, 'Stock must be a whole number >= 0');
  }
  if (body.isFeatured !== undefined) out.isFeatured = body.isFeatured === true || body.isFeatured === 'true';
  Object.keys(out).forEach((k) => out[k] === undefined && delete out[k]);
  return out;
}

// GET /api/products?category=&search=&page=&limit=&sort=&featured=&onlyDeals=
// Backward compatible with ?dailyDeals=true (deals = discounted products).
export const listProducts = asyncHandler(async (req, res) => {
  const { category, search, featured, dailyDeals, onlyDeals, sort, store: storeParam } = req.query;
  const filter = {};

  if (storeParam) {
    const storeDoc = mongoose.isValidObjectId(storeParam)
      ? await Store.findById(storeParam)
      : await Store.findOne({ slug: storeParam });
    if (!storeDoc) {
      return res.json({ products: [], page: 1, limit: 20, total: 0, totalPages: 1 });
    }
    filter.store = storeDoc._id;
  }

  if (category && category !== 'All') filter.category = category;
  if (search) filter.name = { $regex: escapeRegExp(search), $options: 'i' };
  if (featured === 'true') filter.isFeatured = true;
  if (dailyDeals === 'true' || onlyDeals === 'true') {
    filter.originalPrice = { $exists: true, $ne: null, $gt: 0 };
  }

  const sortMap = {
    newest: { createdAt: -1 },
    'price-asc': { price: 1 },
    'price-desc': { price: -1 },
    rating: { ratingAverage: -1, ratingCount: -1 },
    popular: { soldCount: -1, ratingAverage: -1 },
    featured: { isFeatured: -1, createdAt: -1 },
  };
  const sortSpec = sortMap[sort] || { createdAt: -1 };

  const { page, limit, skip } = parsePagination(req);
  const [products, total] = await Promise.all([
    Product.find(filter).sort(sortSpec).skip(skip).limit(limit),
    Product.countDocuments(filter),
  ]);

  const host = hostOf(req);
  const serialized = products.map((p) => serializeProduct(p, host));
  // Deals first by biggest real discount.
  if (dailyDeals === 'true' || onlyDeals === 'true') {
    serialized.sort((a, b) => (b.discountPercent || 0) - (a.discountPercent || 0));
  }

  res.json({
    products: serialized,
    page,
    limit,
    total,
    totalPages: Math.max(1, Math.ceil(total / limit)),
  });
});

// GET /api/products/:id
export const getProduct = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Product not found');
  const product = await Product.findById(req.params.id);
  if (!product) throw new HttpError(404, 'Product not found');
  res.json(serializeProduct(product, hostOf(req)));
});

// POST /api/products (supplier/admin) — JSON or multipart with optional image.
// Suppliers must own an APPROVED store first; admins may sell platform-wide.
export const createProduct = asyncHandler(async (req, res) => {
  const fields = readProductFields(req.body || {});
  const uploaded = req.file?.filename || null;
  const gallery = [...(fields.images || [])];
  // The uploaded file becomes the cover image and leads the gallery.
  if (uploaded && !gallery.includes(uploaded)) gallery.unshift(uploaded);

  let storeId = null;
  if (req.user.role === 'supplier') {
    const store = await Store.findOne({ owner: req.user.id });
    if (!store) {
      throw new HttpError(403, 'Create your store first (Profile → My Store) before adding products');
    }
    if (store.status !== 'approved') {
      throw new HttpError(403, `Your store is ${store.status}. An administrator must approve it before you can sell.`);
    }
    storeId = store._id;
  } else if (req.body?.storeId && mongoose.isValidObjectId(req.body.storeId)) {
    storeId = req.body.storeId;
  }

  const product = await Product.create({
    ...fields,
    images: gallery,
    stock: fields.stock ?? 0,
    seller: req.user.id,
    store: storeId,
    imageUrl: uploaded || gallery[0] || cleanString(req.body?.imageUrl, { max: 500 }) || null,
  });
  res.status(201).json(serializeProduct(product, hostOf(req)));
});

// PUT /api/products/:id (owner/admin)
export const updateProduct = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Product not found');
  const product = await Product.findById(req.params.id);
  if (!product) throw new HttpError(404, 'Product not found');
  assertCanManage(req, product);

  Object.assign(product, readProductFields(req.body || {}, { partial: true }));
  if (req.file?.filename) {
    product.imageUrl = req.file.filename;
    const gallery = [...(product.images || [])];
    if (!gallery.includes(req.file.filename)) gallery.unshift(req.file.filename);
    product.images = gallery;
  }
  await product.save();
  res.json(serializeProduct(product, hostOf(req)));
});

// DELETE /api/products/:id (owner/admin)
export const deleteProduct = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Product not found');
  const product = await Product.findById(req.params.id);
  if (!product) throw new HttpError(404, 'Product not found');
  assertCanManage(req, product);
  await product.deleteOne();
  res.json({ message: 'Product deleted' });
});
