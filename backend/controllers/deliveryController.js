// backend/controllers/deliveryController.js — courier assignments.
import mongoose from 'mongoose';
import Delivery, { serializeDelivery } from '../models/deliveryModel.js';
import SellerOrder from '../models/sellerOrderModel.js';
import Order from '../models/orderModel.js';
import User from '../models/userModel.js';
import { releaseSellerEarnings, recomputeMasterStatus } from '../utils/marketplace.js';
import { notifyUser } from '../models/notificationModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';

async function loadVisible(req, id) {
  if (!mongoose.isValidObjectId(id)) throw new HttpError(404, 'Delivery not found');
  const delivery = await Delivery.findById(id);
  if (!delivery) throw new HttpError(404, 'Delivery not found');
  const role = req.user.role;
  const visible =
    role === 'admin' ||
    String(delivery.seller) === String(req.user.id) ||
    (delivery.courier && String(delivery.courier) === String(req.user.id));
  if (!visible) throw new HttpError(404, 'Delivery not found');
  return delivery;
}

// GET /api/deliveries — admin: all · courier: mine · seller: my store's
export const listDeliveries = asyncHandler(async (req, res) => {
  const filter = {};
  if (req.user.role === 'delivery') filter.courier = req.user.id;
  else if (req.user.role === 'supplier') filter.seller = req.user.id;
  if (req.query.status) filter.status = req.query.status;
  const deliveries = await Delivery.find(filter)
    .populate('courier', 'fullName email')
    .populate('seller', 'fullName email')
    .sort({ createdAt: -1 })
    .limit(200);
  res.json(deliveries.map(serializeDelivery));
});

// PATCH /api/deliveries/:id/assign (admin, or the owning seller) { courierId }
export const assignDelivery = asyncHandler(async (req, res) => {
  const delivery = await loadVisible(req, req.params.id);
  if (req.user.role === 'delivery') {
    throw new HttpError(403, 'Couriers cannot assign deliveries');
  }
  const courierId = req.body?.courierId;
  if (!mongoose.isValidObjectId(courierId)) throw new HttpError(400, 'A valid courierId is required');
  const courier = await User.findById(courierId);
  if (!courier || courier.role !== 'delivery') {
    throw new HttpError(400, 'Courier not found (user must have the delivery role)');
  }
  delivery.courier = courier._id;
  if (delivery.status === 'unassigned') delivery.status = 'assigned';
  if (req.body?.notes !== undefined) delivery.notes = cleanString(req.body.notes, { max: 500 });
  await delivery.save();
  await notifyUser(
    courier._id,
    'delivery',
    'New delivery assigned',
    `You were assigned a delivery from ${delivery.notes ? '' : ''}store order ${String(delivery.sellerOrder).slice(-8)}.`,
    '/deliveries',
  );
  const populated = await Delivery.findById(delivery._id)
    .populate('courier', 'fullName email')
    .populate('seller', 'fullName email');
  res.json(serializeDelivery(populated));
});

// PATCH /api/deliveries/:id/status (assigned courier or admin)
export const updateDeliveryStatus = asyncHandler(async (req, res) => {
  const delivery = await loadVisible(req, req.params.id);
  const isCourier = delivery.courier && String(delivery.courier) === String(req.user.id);
  if (!isCourier && req.user.role !== 'admin') {
    throw new HttpError(403, 'Only the assigned courier or an admin can update this delivery');
  }
  const status = req.body?.status;
  if (!['assigned', 'picked_up', 'delivered', 'failed'].includes(status)) {
    throw new HttpError(400, 'status must be assigned, picked_up, delivered or failed');
  }
  if (req.body?.notes !== undefined) delivery.notes = cleanString(req.body.notes, { max: 500 });

  const sellerOrder = await SellerOrder.findById(delivery.sellerOrder);
  delivery.status = status;
  if (status === 'picked_up') delivery.pickedUpAt = new Date();
  if (status === 'delivered') delivery.deliveredAt = new Date();
  await delivery.save();

  if (sellerOrder) {
    if (status === 'picked_up' && sellerOrder.status !== 'delivered') {
      sellerOrder.status = 'shipped';
      await sellerOrder.save();
    } else if (status === 'delivered') {
      sellerOrder.status = 'delivered';
      sellerOrder.deliveredAt = new Date();
      await sellerOrder.save();
      await releaseSellerEarnings(sellerOrder);
      await notifyUser(
        sellerOrder.buyer,
        'delivery',
        `Order from ${sellerOrder.storeName} delivered`,
        'Your parcel has been delivered. Thank you for shopping on M2 Shop!',
        '/orders',
      );
    }
    const master = await Order.findById(sellerOrder.customerOrder);
    if (master) await recomputeMasterStatus(master);
  }

  const populated = await Delivery.findById(delivery._id)
    .populate('courier', 'fullName email')
    .populate('seller', 'fullName email');
  res.json(serializeDelivery(populated));
});
