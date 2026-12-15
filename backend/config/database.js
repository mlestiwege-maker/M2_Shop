// backend/config/database.js
import mongoose from 'mongoose';

export async function connectDB(uri = process.env.MONGO_URI) {
  mongoose.set('strictQuery', true);
  await mongoose.connect(uri, { serverSelectionTimeoutMS: 5000 });
  console.log('✅ MongoDB connected');
}

export async function disconnectDB() {
  await mongoose.disconnect();
  console.log('MongoDB connection closed');
}
