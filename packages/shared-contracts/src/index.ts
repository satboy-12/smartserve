export type StaffRole = 'kitchen' | 'waiter' | 'cashier' | 'admin';

export type OrderStatus =
  | 'placed'
  | 'accepted'
  | 'preparing'
  | 'ready'
  | 'served'
  | 'cancelled';

export type PaymentStatus =
  | 'pending'
  | 'authorized'
  | 'paid'
  | 'failed'
  | 'refunded';

export type PaymentMethod = 'online' | 'counter';

export type TableSessionStatus = 'active' | 'bill_requested' | 'closed' | 'expired';

export type TableRequestType = 'waiter_assistance' | 'bill_request';

export type TableRequestStatus = 'pending' | 'acknowledged' | 'resolved';

export interface StaffProfile {
  id: string;
  user_id: string;
  restaurant_id: string;
  full_name: string;
  role: StaffRole;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}
