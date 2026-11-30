// Static dummy data - no database needed for this demo.
const packages = [
  { id: 1, title: 'Goa Beach Getaway',        destination: 'Goa',         category: 'Beach',     days: 4, price: 15000, discountPercent: 20 },
  { id: 2, title: 'Himalayan Trek',           destination: 'Manali',      category: 'Mountain',  days: 6, price: 22000, discountPercent: 15 },
  { id: 3, title: 'Rajasthan Heritage Tour',  destination: 'Jaipur',      category: 'Cultural',  days: 5, price: 18000, discountPercent: 0  },
  { id: 4, title: 'Kerala Backwaters',        destination: 'Alleppey',    category: 'Beach',     days: 3, price: 12000, discountPercent: 10 },
  { id: 5, title: 'Ranthambore Safari',       destination: 'Ranthambore', category: 'Wildlife',  days: 3, price: 16000, discountPercent: 0  },
  { id: 6, title: 'Ladakh Road Adventure',    destination: 'Leh',         category: 'Adventure', days: 7, price: 30000, discountPercent: 5  },
];

module.exports = { packages };
