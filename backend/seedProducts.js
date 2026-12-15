// backend/seedProducts.js
import mongoose from 'mongoose';
import Product from './models/productModel.js';
import 'dotenv/config';

const seedProducts = async () => {
  try {
    await mongoose.connect(process.env.MONGO_URI);

    await Product.deleteMany();

    await Product.insertMany([
      { name: 'Laptop',             price: 1299.99, category: 'Electronics', description: 'High-performance laptop for work, study, and gaming.',         imageUrl: 'laptop.png'      },
      { name: 'Smartphone',         price:  799.99, category: 'Electronics', description: 'Latest smartphone with sharp display and powerful battery.',     imageUrl: 'phone.png'       },
      { name: 'Wireless Headphones',price:  199.99, category: 'Electronics', description: 'Comfortable over-ear headphones with active noise cancelling.',    imageUrl: 'headphones.png'  },
      { name: 'Smart TV',           price:  899.99, category: 'Electronics', description: '55" 4K smart TV with streaming apps and voice remote.',            imageUrl: 'tv.png'          },
      { name: 'Modern Sofa Set',    price: 1499.99, category: 'Furniture',   description: 'Premium fabric sofa set for a comfortable living room.',        imageUrl: 'sofa.png'        },
      { name: 'Bestseller Novel',   price:   14.99, category: 'Books',       description: 'A captivating bestseller for your next reading session.',       imageUrl: 'book.png'        },
      { name: 'Fitness Watch',      price:   249.99, category: 'Sports',     description: 'Track your steps, heart rate, sleep, and workouts.',          imageUrl: 'watch.png'       },
      { name: 'Casual Hoodie',      price:   49.99,  category: 'Clothing',   description: 'Soft cotton fleece hoodie for everyday wear.',                   imageUrl: 'hoodie.png'      },
    ]);

    console.log('Products seeded!');
    process.exit();
  } catch (err) {
    console.error(err);
    process.exit(1);
  }
};

seedProducts();
