"""check_tenant_integrity, ensure_dev_login and retry_pending_leads."""
import os
from datetime import date
from io import StringIO
from unittest import mock

from django.contrib.auth import get_user_model
from django.core.management import call_command
from django.test import TestCase, override_settings

from api.models import Attendance, Shop, Staff

User = get_user_model()


def run(name, **kwargs):
    out = StringIO()
    call_command(name, stdout=out, **kwargs)
    return out.getvalue()


class CheckTenantIntegrityTests(TestCase):
    def setUp(self):
        self.a = Shop.objects.create(name='Alpha', slug='alpha')
        self.b = Shop.objects.create(name='Beta', slug='beta')
        self.staff_a = Staff.all_objects.create(shop=self.a, name='Asha', phone='9000000001')

    def test_clean_data_passes(self):
        Attendance.all_objects.create(shop=self.a, staff=self.staff_a, date=date(2026, 10, 1))
        self.assertIn('Tenant integrity OK.', run('check_tenant_integrity'))

    def test_row_in_a_different_shop_than_its_parent_is_reported(self):
        row = Attendance.all_objects.create(shop=self.a, staff=self.staff_a, date=date(2026, 10, 1))
        Attendance.all_objects.filter(pk=row.pk).update(shop=self.b)
        out = run('check_tenant_integrity')
        self.assertIn('Attendance.staff: 1 row(s) in a different shop than their parent', out)
        self.assertIn('1 problem row(s).', out)

    def test_row_with_no_shop_is_reported(self):
        Staff.all_objects.filter(pk=self.staff_a.pk).update(shop=None)
        out = run('check_tenant_integrity')
        self.assertIn('Staff: 1 row(s) with no shop', out)
        self.assertNotIn('Tenant integrity OK.', out)


class EnsureDevLoginTests(TestCase):
    env = {'DEV_USER_EMAIL': ' Dev@Example.com ', 'DEV_USER_PASSWORD': 's3cret-pass'}

    @override_settings(DEBUG=False)
    def test_does_nothing_without_debug(self):
        with mock.patch.dict(os.environ, self.env):
            self.assertIn('skipped', run('ensure_dev_login'))
        self.assertFalse(User.objects.filter(username='dev@example.com').exists())

    @override_settings(DEBUG=True)
    def test_does_nothing_without_credentials(self):
        with mock.patch.dict(os.environ, {'DEV_USER_EMAIL': 'dev@example.com', 'DEV_USER_PASSWORD': ''}):
            self.assertIn('skipped', run('ensure_dev_login'))
        self.assertFalse(User.objects.filter(username='dev@example.com').exists())

    @override_settings(DEBUG=True)
    def test_creates_or_reactivates_the_account_with_the_password(self):
        User.objects.create_user('dev@example.com', 'dev@example.com', 'old', is_active=False)
        with mock.patch.dict(os.environ, self.env):
            run('ensure_dev_login')
        user = User.objects.get(username='dev@example.com')
        self.assertTrue(user.is_active)
        self.assertTrue(user.check_password('s3cret-pass'))
        self.assertEqual(User.objects.filter(username__iexact='dev@example.com').count(), 1)


class RetryPendingLeadsTests(TestCase):
    def test_reports_the_retry_counts(self):
        with mock.patch('api.management.commands.retry_pending_leads.EmailService.retry_pending',
                        return_value={'retried': 3, 'sent': 2, 'pending': 1}) as retry:
            out = run('retry_pending_leads')
        retry.assert_called_once()
        self.assertIn('Retried 3 lead(s); 2 sent, 1 still pending.', out)
