"""Seed three checklist schema variants and three jobs for the demo technician."""

from datetime import timedelta

from django.core.management.base import BaseCommand
from django.utils import timezone

from apps.checklists.models import ChecklistSchema
from apps.jobs.models import Job
from apps.users.models import User
from apps.users.roles import TECHNICIAN_GROUP


class Command(BaseCommand):
    help = (
        'Creates 3 checklist schemas (variants) and 3 pending jobs assigned to the '
        'first technician user. Run after seed_roles.'
    )

    def handle(self, *args, **options):
        tech = User.objects.filter(groups__name=TECHNICIAN_GROUP).first()
        if not tech:
            self.stderr.write('No technician user found. Run: python manage.py seed_roles')
            return

        ChecklistSchema.objects.get_or_create(
            job_type='electrical_safety',
            version=1,
            defaults={
                'fields': [
                    {
                        'key': 'baseline',
                        'type': 'text',
                        'label': 'Baseline check',
                        'required': False,
                    },
                ],
            },
        )
        s_elec_v2, _ = ChecklistSchema.objects.get_or_create(
            job_type='electrical_safety',
            version=2,
            defaults={
                'fields': [
                    {
                        'key': 'client_signature',
                        'type': 'signature',
                        'label': 'Client sign-off',
                        'required': True,
                    },
                ],
            },
        )

        s_hvac, _ = ChecklistSchema.objects.get_or_create(
            job_type='hvac_service',
            version=1,
            defaults={
                'fields': [
                    {
                        'key': 'work_notes',
                        'type': 'text_area',
                        'label': 'Work notes',
                        'required': False,
                        'max_length': 2000,
                    },
                ],
            },
        )

        s_plumb, _ = ChecklistSchema.objects.get_or_create(
            job_type='plumbing_inspection',
            version=1,
            defaults={
                'fields': [
                    {
                        'key': 'pressure_ok',
                        'type': 'checkbox',
                        'label': 'Pressure OK',
                        'required': True,
                    },
                    {
                        'key': 'photo_inlet',
                        'type': 'photo',
                        'label': 'Inlet photo',
                        'required': False,
                        'max_photos': 2,
                    },
                ],
            },
        )

        Job.objects.filter(customer_name__startswith='Phase3 Demo —').delete()

        # Real addresses so navigation / geocoding works in the demo app.
        demo_entries = [
            ('Phase3 Demo — HVAC',           s_hvac,    '+15555550101', '350 5th Ave, New York, NY 10118'),
            ('Phase3 Demo — Plumbing',        s_plumb,   '+15555550102', '1600 Pennsylvania Ave NW, Washington, DC 20500'),
            ('Phase3 Demo — Electrical v2',   s_elec_v2, '+15555550103', '1 Infinite Loop, Cupertino, CA 95014'),
        ]

        now = timezone.now()
        for i, (name, schema, phone, address) in enumerate(demo_entries, start=1):
            job = Job.objects.create(
                customer_name=name,
                customer_phone=phone,
                address=address,
                description='Seeded job for Phase 3 checklist workflow.',
                notes='',
                scheduled_start=now + timedelta(days=i),
                scheduled_end=now + timedelta(days=i, hours=2),
                status=Job.PENDING,
                assigned_technician=tech,
                checklist_schema=schema,
            )
            self.stdout.write(self.style.SUCCESS(f'Created job #{job.id} ({name}) @ {address}'))

        self.stdout.write(
            self.style.SUCCESS(
                'Phase 3 checklist seed complete (3 schema variants + 3 jobs).'
            )
        )
