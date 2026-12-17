"""Collect Payment keeps the order and the customer's running due in step,
and the lead endpoints refuse bodies that are not a JSON object."""
import json

from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from api.models import Customer, Lead, Order, PaymentStatus, Shop


class CollectPaymentTests(TestCase):
    def setUp(self):
        self.shop = Shop.objects.create(name='Alpha Wash', slug='alpha')
        self.client = APIClient()
        # The customer owes 400 in all: 250 on this order, 150 on another one.
        self.customer = Customer.objects.create(shop=self.shop, name='Ravi', phone='9811111111',
                                                due_amount=400)
        self.order = Order.objects.create(shop=self.shop, customer=self.customer, customer_name='Ravi',
                                          customer_phone='9811111111', total_amount=250, due_amount=250)

    def pay(self, amount, order=None):
        order = order or self.order
        return self.client.post(f'/api/orders/{order.id}/payment/?shop=alpha',
                                {'amount': amount}, format='json')

    def test_over_collecting_only_clears_this_orders_due(self):
        r = self.pay(1000)
        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data['paid_amount'], r.data['due_amount']), (250.0, 0.0))
        self.customer.refresh_from_db()
        self.assertEqual(self.customer.due_amount, 150.0)  # the other order is still owed

    def test_audit_log_records_the_amount_applied(self):
        self.pay(1000)
        entry = self.order.audit_log.get(title='Payment Collected')
        self.assertTrue(entry.detail.startswith('₹250 via'), entry.detail)

    def test_partial_payments_reduce_the_customer_due_by_what_was_paid(self):
        self.pay(100)
        self.pay(100)
        self.customer.refresh_from_db()
        self.assertEqual(self.customer.due_amount, 200.0)

    def test_paying_a_settled_order_changes_nothing(self):
        self.pay(250)
        r = self.pay(50)
        self.assertEqual(r.data['payment_status'], PaymentStatus.PAID)
        self.customer.refresh_from_db()
        self.assertEqual(self.customer.due_amount, 150.0)

    def test_non_finite_and_bad_amounts_are_rejected(self):
        for amount in ('nan', 'NaN', 'inf', '-inf', 'abc', -5, 0):
            with self.subTest(amount=amount):
                self.assertEqual(self.pay(amount).status_code, 400)
        self.order.refresh_from_db()
        self.assertEqual(self.order.paid_amount, 0.0)

    def test_unknown_payment_method_is_rejected(self):
        r = self.client.post(f'/api/orders/{self.order.id}/payment/?shop=alpha',
                             {'amount': 50, 'payment_method': 'BITCOIN'}, format='json')
        self.assertEqual(r.status_code, 400)


@override_settings(PUBLIC_LEAD_ORIGINS=['https://www.washnlaundry.com'], RAG_API_KEY='k')
class LeadBodyTests(TestCase):
    def setUp(self):
        Shop.objects.create(name='Alpha Wash', slug='alpha')

    def test_public_lead_rejects_a_non_object_body(self):
        for body in ('[]', '"hi"', '42', 'null'):
            with self.subTest(body=body):
                r = self.client.post('/api/leads/public/', body, content_type='application/json',
                                     HTTP_ORIGIN='https://www.washnlaundry.com')
                self.assertEqual(r.status_code, 400)
        self.assertFalse(Lead.all_objects.exists())

    def test_chat_lead_rejects_a_non_object_body(self):
        r = self.client.post('/api/leads/', json.dumps(['x']), content_type='application/json',
                             HTTP_AUTHORIZATION='Bearer k')
        self.assertEqual(r.status_code, 400)
