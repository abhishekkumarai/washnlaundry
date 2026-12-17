"""Per-shop import for the Backup & Data Export sections."""
import json
from datetime import date, datetime
from unittest import mock

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from api import backup_export_service as exporter
from api import backup_import_service as importer
from api.models import Attendance, Credit, Expense, Order, SalaryPayment, Shop, Staff
from api.tenancy import tenant_context


def upload(text, name='f.csv'):
    return SimpleUploadedFile(name, text.encode('utf-8'))


class BackupImportTests(TestCase):
    def setUp(self):
        self.shop = Shop.objects.create(name='A', slug='shop-a')
        self.other = Shop.objects.create(name='B', slug='shop-b')
        self.client = APIClient()

    def post(self, section, text, name='f.csv', shop=None, **extra):
        shop = shop or self.shop
        return self.client.post(
            f'/api/backup/import/{section}/?shop={shop.id}',
            {'file': upload(text, name), **extra}, format='multipart')

    def test_export_with_no_active_shop_exports_nothing(self):
        Staff.objects.create(shop=self.shop, name='Asha', phone='9876543210')
        Staff.objects.create(shop=self.other, name='Ben', phone='9876543211')
        # No tenant: never every shop's rows.
        self.assertEqual(exporter._tenant_filter(Staff.all_objects.all()).count(), 0)
        with tenant_context(self.shop):
            names = list(exporter._tenant_filter(Staff.all_objects.all()).values_list('name', flat=True))
        self.assertEqual(names, ['Asha'])

    def test_staff_import_is_per_shop_and_idempotent(self):
        csv_text = ('ID,Name,Role,Phone,Email,Monthly Wage,Status,App Login,Start Date\n'
                    ',Asha,Washer,9876543210,,12000,ACTIVE,Yes,2026-01-05\n')
        r = self.post('staff', csv_text)
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data['created'], 1)
        # The file saying "App Login: Yes" must never grant sign-in.
        self.assertFalse(Staff.objects.get(shop=self.shop).has_app_login)
        again = self.post('staff', csv_text)
        self.assertEqual((again.data['created'], again.data['skipped_existing']), (0, 1))
        self.assertEqual(Staff.objects.filter(shop=self.other).count(), 0)

    def test_attendance_needs_existing_staff_and_reports_row_errors(self):
        text = 'Staff Name,Date,Status,Check-in Time,Notes\nGhost,2026-10-01,PRESENT,,\n'
        r = self.post('attendance', text)
        self.assertEqual(r.data['failed'], 1)
        self.assertEqual(r.data['errors'][0]['row'], 2)
        Staff.objects.create(shop=self.shop, name='Ghost', phone='9000000001')
        r = self.post('attendance', text)
        self.assertEqual(r.data['created'], 1)
        self.assertTrue(Attendance.objects.filter(shop=self.shop).exists())

    def test_payroll_expenses_credits_orders(self):
        Staff.objects.create(shop=self.shop, name='Asha', phone='9876543210')
        r = self.post('payroll', 'Staff Name,Month,Amount,Paid On,Payment Method,Type,Notes\n'
                      'Asha,2026-10-01,5000,2026-10-05 10:00:00,CASH,Salary Payout,\n')
        self.assertEqual(r.data['created'], 1, r.data)
        self.assertEqual(SalaryPayment.objects.filter(shop=self.shop).count(), 1)
        r = self.post('expenses', 'Title,Category,Amount,Payment Method,Date,Notes\n'
                      'Detergent,Supplies,900,CASH,2026-10-02 09:00:00,\n')
        self.assertEqual(r.data['created'], 1, r.data)
        r = self.post('credits', 'Title,Category,Amount,Payment Method,Date,Notes\n'
                      'Advance,Advances,300,UPI,2026-10-02 09:00:00,\n')
        self.assertEqual(r.data['created'], 1, r.data)
        self.assertEqual(Credit.objects.filter(shop=self.shop).count(), 1)
        r = self.post('orders', 'Order Number,Customer Name,Customer Phone,Status,Total Amount,Paid Amount\n'
                      'X-1,Ravi,9811111111,DELIVERED,500,500\n')
        self.assertEqual(r.data['created'], 1, r.data)
        self.assertEqual(Order.objects.get(shop=self.shop).order_number, 'X-1')

    def test_bad_value_is_a_row_error_not_a_crash(self):
        r = self.post('expenses', 'Title,Category,Amount,Payment Method,Date,Notes\n'
                      'Oops,Supplies,abc,CASH,2026-10-02,\n')
        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data['created'], r.data['failed']), (0, 1))

    def test_dry_run_writes_nothing(self):
        r = self.post('staff', 'Name,Phone\nAsha,9876543210\n', dry_run='true')
        self.assertEqual(r.data['created'], 1)
        self.assertEqual(Staff.objects.count(), 0)

    def test_unknown_section_and_missing_file(self):
        self.assertEqual(self.post('customers', 'a\n1\n').status_code, 400)
        r = self.client.post(f'/api/backup/import/staff/?shop={self.shop.id}', {}, format='multipart')
        self.assertEqual(r.status_code, 400)

    def test_export_then_import_round_trips_into_another_shop(self):
        staff = Staff.objects.create(shop=self.shop, name='Asha', phone='9876543210', monthly_wage=9000)
        Attendance.objects.create(shop=self.shop, staff=staff, date=date(2026, 10, 1), status='PRESENT')
        with tenant_context(self.shop):
            staff_csv = exporter.export_section_csv('staff')
            att_json = json.dumps(exporter.export_section_json('attendance'))
        self.assertEqual(self.post('staff', staff_csv, shop=self.other).data['created'], 1)
        r = self.post('attendance', att_json, 'a.json', shop=self.other)
        self.assertEqual(r.data['created'], 1, r.data)
        self.assertEqual(Attendance.objects.filter(shop=self.other).count(), 1)

    def test_timestamps_survive_the_round_trip(self):
        when = timezone.make_aware(datetime(2026, 10, 5, 23, 30))  # shop-local, late evening
        staff = Staff.objects.create(shop=self.shop, name='Asha', phone='9876543210')
        SalaryPayment.objects.create(shop=self.shop, staff=staff, month=date(2026, 10, 1),
                                     amount=5000, paid_on=when)
        with tenant_context(self.shop):
            staff_csv = exporter.export_section_csv('staff')
            payroll_csv = exporter.export_section_csv('payroll')
            expenses_csv = exporter.export_section_csv('expenses')
        # Exported in shop time, as the owner sees it, not UTC.
        self.assertIn('2026-10-05 23:30:00', payroll_csv)
        self.post('staff', staff_csv, shop=self.other)
        self.assertEqual(self.post('payroll', payroll_csv, shop=self.other).data['created'], 1)
        self.post('expenses', expenses_csv, shop=self.other)
        self.assertEqual(SalaryPayment.objects.get(shop=self.other).paid_on, when)
        self.assertEqual(Expense.objects.get(shop=self.other).date, when)

    def test_expenses_before_payroll_does_not_duplicate_salary_expenses(self):
        staff = Staff.objects.create(shop=self.shop, name='Asha', phone='9876543210')
        SalaryPayment.objects.create(shop=self.shop, staff=staff, month=date(2026, 10, 1),
                                     amount=5000, paid_on=timezone.make_aware(datetime(2026, 10, 5, 10)))
        Expense.objects.create(shop=self.shop, title='Detergent', category='Supplies', amount=900)
        with tenant_context(self.shop):
            files = {k: exporter.export_section_csv(k) for k in ('staff', 'expenses', 'payroll')}
        for section in ('staff', 'expenses', 'payroll'):  # the "wrong" order
            r = self.post(section, files[section], shop=self.other)
            self.assertEqual(r.data['failed'], 0, r.data)
        self.assertEqual(Expense.objects.filter(shop=self.other).count(), 2)
        payout = SalaryPayment.objects.get(shop=self.other)
        self.assertEqual(payout.expense.title, 'Salary — Asha (Oct 2026)')

    def test_unreadable_files_are_a_400_with_a_reason(self):
        cases = [
            (b'{not json', 'f.json', 'not valid JSON'),
            (b'{"just": "an object"}', 'f.json', 'Expected a JSON list'),
            (b'', 'f.csv', 'no header row'),
            (b'Name\nAs\xe9', 'f.csv', 'UTF-8'),  # latin-1, not UTF-8
        ]
        for raw, name, reason in cases:
            with self.subTest(name=name, raw=raw):
                r = self.client.post(f'/api/backup/import/staff/?shop={self.shop.id}',
                                     {'file': SimpleUploadedFile(name, raw)}, format='multipart')
                self.assertEqual(r.status_code, 400)
                self.assertIn(reason, r.data['detail'])

    def test_too_many_rows_is_refused_before_anything_is_written(self):
        with mock.patch.object(importer, 'MAX_ROWS', 2):
            r = self.post('staff', 'Name,Phone\nA,9000000001\nB,9000000002\nC,9000000003\n')
        self.assertEqual(r.status_code, 400)
        self.assertEqual(Staff.objects.count(), 0)

    def test_full_backup_json_without_the_section_imports_nothing(self):
        backup = json.dumps({'version': '1.0', 'sections': {'orders': {'records': []}}})
        r = self.post('staff', backup, 'backup.json')
        self.assertEqual((r.status_code, r.data['total'], r.data['created']), (200, 0, 0))

    def test_bad_time_and_unknown_choice_are_row_errors(self):
        Staff.objects.create(shop=self.shop, name='Asha', phone='9876543210')
        r = self.post('attendance', 'Staff Name,Date,Status,Check-in Time\n'
                      'Asha,2026-10-01,PRESENT,9am\nAsha,2026-10-02,SLEEPING,\n')
        self.assertEqual((r.data['created'], r.data['failed']), (0, 2), r.data)
        self.assertIn('valid time', r.data['errors'][0]['error'])
        self.assertIn('unknown status', r.data['errors'][1]['error'])

    def test_payroll_rejects_an_ambiguous_staff_name(self):
        Staff.objects.create(shop=self.shop, name='Asha', phone='9876543210')
        Staff.objects.create(shop=self.shop, name='asha', phone='9876543211')
        r = self.post('payroll', 'Staff Name,Month,Amount\nAsha,2026-10-01,5000\n')
        self.assertEqual(r.data['failed'], 1)
        self.assertIn('more than one staff member', r.data['errors'][0]['error'])

