from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ('checklists', '0001_initial'),
    ]

    operations = [
        migrations.AlterField(
            model_name='mediaupload',
            name='s3_url',
            field=models.URLField(blank=True, max_length=2000),
        ),
    ]
