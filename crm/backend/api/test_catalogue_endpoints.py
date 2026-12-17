"""Default service catalogue, load-defaults, services import validation, and
the orders/changes poll's handling of a naive `since`."""
import json
from datetime import timedelta

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from api import default_services
from api.models import GarmentCategory, GarmentItem, Order, Shop


class DefaultServicesTests(TestCase):
    def setUp(self):
        self.shop = Shop.objects.create(name='Alpha Wash', slug='alpha')
        self.other = Shop.objects.create(name='Beta Wash', slug='beta')
        self.client = APIClient()

    def test_catalogue_lists_every_default_category_and_item(self):
        r = self.client.get('/api/categories/default-services/?shop=alpha')
        self.assertEqual(r.status_code, 200)
        self.assertEqual([c['name'] for c in r.data],
                         [name for name, _, _ in default_services.DEFAULT_SERVICE_CATALOGUE])
        for cat, (_, _, items) in zip(r.data, default_services.DEFAULT_SERVICE_CATALOGUE):
            self.assertEqual(cat['item_count'], len(items))
            self.assertTrue(all(i['unit_label'] for i in cat['items']))
        self.assertFalse(GarmentItem.all_objects.filter(shop=self.shop).exists())  # read-only

    def test_load_defaults_is_repeatable_and_per_shop(self):
        first = self.client.post('/api/categories/load-defaults/?shop=alpha').data
        expected_items = sum(len(items) for _, _, items in default_services.DEFAULT_SERVICE_CATALOGUE)
        self.assertEqual(first['items_created'], expected_items)
        again = self.client.post('/api/categories/load-defaults/?shop=alpha').data
        self.assertEqual((again['categories_created'], again['items_created']), (0, 0))
        self.assertEqual(GarmentItem.all_objects.filter(shop=self.shop).count(), expected_items)
        self.assertFalse(GarmentItem.all_objects.filter(shop=self.other).exists())

    def test_overwrite_resets_a_changed_default_price(self):
        self.client.post('/api/categories/load-defaults/?shop=alpha')
        name, price = (lambda item: (item[0], item[1]))(default_services.DEFAULT_SERVICE_CATALOGUE[0][2][0])
        item = GarmentItem.all_objects.get(shop=self.shop, name=name,
                                           category__name=default_services.DEFAULT_SERVICE_CATALOGUE[0][0])
        GarmentItem.all_objects.filter(pk=item.pk).update(price=1)
        self.client.post('/api/categories/load-defaults/?shop=alpha', {'overwrite': 'false'})
        item.refresh_from_db()
        self.assertEqual(item.price, 1)
        self.client.post('/api/categories/load-defaults/?shop=alpha', {'overwrite': 'true'})
        item.refresh_from_db()
        self.assertEqual(item.price, price)


class ServicesImportValidationTests(TestCase):
    def setUp(self):
        Shop.objects.create(name='Alpha Wash', slug='alpha')
        self.client = APIClient()

    def commit(self, mapping, file=True):
        data = {'mapping': mapping}
        if file:
            data['file'] = SimpleUploadedFile('s.csv', b'Category,Item,Price\nWash,Shirt,40\n')
        return self.client.post('/api/categories/import/commit/?shop=alpha', data, format='multipart')

    def test_needs_a_file_and_a_full_mapping(self):
        full = json.dumps({'category': 'Category', 'name': 'Item', 'price': 'Price'})
        self.assertEqual(self.commit(full, file=False).status_code, 400)
        self.assertEqual(self.commit('{broken').status_code, 400)
        self.assertEqual(self.commit(json.dumps({'category': 'Category', 'name': 'Item'})).status_code, 400)
        self.assertEqual(self.commit(json.dumps(['category'])).status_code, 400)
        self.assertFalse(GarmentCategory.all_objects.exists())

    def test_preview_needs_a_file(self):
        r = self.client.post('/api/categories/import/preview/?shop=alpha', {}, format='multipart')
        self.assertEqual(r.status_code, 400)


class OrderChangesTests(TestCase):
    def setUp(self):
        self.shop = Shop.objects.create(name='Alpha Wash', slug='alpha')
        self.client = APIClient()

    def test_naive_since_is_read_as_shop_time(self):
        order = Order.objects.create(shop=self.shop, customer_name='Ravi', customer_phone='9811111111')
        before = timezone.localtime(order.updated_at - timedelta(seconds=1)).replace(tzinfo=None)
        r = self.client.get('/api/orders/changes/', {'since': before.isoformat()}, HTTP_X_TENANT_ID='alpha')
        self.assertEqual([o['id'] for o in r.data['orders']], [str(order.id)])
        after = timezone.localtime(order.updated_at + timedelta(seconds=1)).replace(tzinfo=None)
        r = self.client.get('/api/orders/changes/', {'since': after.isoformat()}, HTTP_X_TENANT_ID='alpha')
        self.assertEqual(r.data['orders'], [])

    def test_missing_or_garbage_since_returns_nothing_but_a_cursor(self):
        Order.objects.create(shop=self.shop, customer_name='Ravi', customer_phone='9811111111')
        for since in ('', 'yesterday'):
            with self.subTest(since=since):
                r = self.client.get('/api/orders/changes/', {'since': since}, HTTP_X_TENANT_ID='alpha')
                self.assertEqual(r.data['orders'], [])
                self.assertTrue(r.data['now'])
