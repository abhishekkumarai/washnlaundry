"""Role gates with API_AUTH_ENFORCED on: who may reach each shop-scoped endpoint.

One table drives every check, so a new owner-only endpoint left on the default
IsStaff (or an accidental AllowAny) shows up as a single failing row.
"""
from unittest import mock

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from api.models import Shop, ShopMembership, ShopRole

User = get_user_model()

# Owner only: money, people, reports, settings, backups.
OWNER_ONLY_GET = [
    '/api/expenses/', '/api/credits/', '/api/credit-categories/', '/api/staff/',
    '/api/attendance/', '/api/salary-payments/', '/api/salary-advances/',
    '/api/payroll/', '/api/reports/', '/api/dashboard/stats/', '/api/link-requests/',
    '/api/backup/export/?export_format=json', '/api/backup/export/staff/',
]
# Staff and owner: the counter's daily work.
STAFF_GET = ['/api/orders/', '/api/customers/']
# Staff may read, only the owner may write.
STAFF_READ_ONLY = ['/api/categories/', '/api/items/', '/api/service-areas/', '/api/time-slots/']


@override_settings(GOOGLE_CLIENT_ID='c', API_AUTH_ENFORCED=True)
class AuthEnforcementTests(TestCase):
    def setUp(self):
        self.shop = Shop.objects.create(name='Alpha Wash', slug='alpha')
        self.owner = User.objects.create_user('owner@x.com', 'owner@x.com', 'pw')
        self.staff = User.objects.create_user('staff@x.com', 'staff@x.com', 'pw')
        self.stranger = User.objects.create_user('nobody@x.com', 'nobody@x.com', 'pw')
        ShopMembership.objects.create(user=self.owner, shop=self.shop, role=ShopRole.OWNER, is_default=True)
        ShopMembership.objects.create(user=self.staff, shop=self.shop, role=ShopRole.STAFF, is_default=True)
        patcher = mock.patch('api.auth.id_token.verify_oauth2_token')
        self.verify = patcher.start()
        self.addCleanup(patcher.stop)
        self.client = APIClient()

    def get(self, path, email=None):
        headers = {'HTTP_X_TENANT_ID': 'alpha'}
        if email:
            self.verify.return_value = {'email': email, 'email_verified': True}
            headers['HTTP_AUTHORIZATION'] = 'Bearer tok'
        return self.client.get(path, **headers)

    def assertDenied(self, response, path, who):
        self.assertIn(response.status_code, (401, 403), f'{who} reached {path}: {response.status_code}')

    def test_signed_out_reaches_nothing_shop_scoped(self):
        for path in OWNER_ONLY_GET + STAFF_GET + STAFF_READ_ONLY:
            with self.subTest(path=path):
                self.assertDenied(self.get(path), path, 'anonymous')

    def test_signed_in_stranger_reaches_nothing_shop_scoped(self):
        for path in OWNER_ONLY_GET + STAFF_GET + STAFF_READ_ONLY:
            with self.subTest(path=path):
                self.assertDenied(self.get(path, 'nobody@x.com'), path, 'stranger')

    def test_staff_cannot_reach_owner_only_endpoints(self):
        for path in OWNER_ONLY_GET:
            with self.subTest(path=path):
                self.assertDenied(self.get(path, 'staff@x.com'), path, 'staff')

    def test_staff_can_do_counter_work_and_read_the_catalogue(self):
        for path in STAFF_GET + STAFF_READ_ONLY:
            with self.subTest(path=path):
                self.assertEqual(self.get(path, 'staff@x.com').status_code, 200, path)

    def test_staff_cannot_write_the_catalogue(self):
        self.verify.return_value = {'email': 'staff@x.com', 'email_verified': True}
        r = self.client.post('/api/categories/', {'name': 'Sneakers'}, format='json',
                             HTTP_AUTHORIZATION='Bearer tok', HTTP_X_TENANT_ID='alpha')
        self.assertEqual(r.status_code, 403)

    def test_owner_reaches_everything(self):
        for path in OWNER_ONLY_GET + STAFF_GET + STAFF_READ_ONLY:
            with self.subTest(path=path):
                self.assertEqual(self.get(path, 'owner@x.com').status_code, 200, path)

    def test_backup_import_is_owner_only(self):
        csv = SimpleUploadedFile('s.csv', b'Name,Phone\nAsha,9876543210\n')
        for email in (None, 'staff@x.com'):
            headers = {'HTTP_X_TENANT_ID': 'alpha'}
            if email:
                self.verify.return_value = {'email': email, 'email_verified': True}
                headers['HTTP_AUTHORIZATION'] = 'Bearer tok'
            csv.seek(0)
            r = self.client.post('/api/backup/import/staff/', {'file': csv}, format='multipart', **headers)
            self.assertDenied(r, 'backup import', email or 'anonymous')

    def test_a_bad_token_is_rejected_not_treated_as_anonymous(self):
        self.verify.side_effect = ValueError('bad signature')
        r = self.client.get('/api/orders/', HTTP_AUTHORIZATION='Bearer forged', HTTP_X_TENANT_ID='alpha')
        self.assertEqual(r.status_code, 401)
