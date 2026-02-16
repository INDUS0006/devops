"""
Serializers for main_login app
"""
from rest_framework import serializers
from django.contrib.auth import authenticate
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.hashers import make_password
from django.db import IntegrityError
from .models import User, Role, FinancialDetails


class RoleSerializer(serializers.ModelSerializer):
    """Serializer for Role model"""
    class Meta:
        model = Role
        fields = ['id', 'name', 'description']


class FinancialDetailsSerializer(serializers.ModelSerializer):
    """Serializer for FinancialDetails model"""
    password2 = serializers.CharField(write_only=True, required=True)
    first_name = serializers.SerializerMethodField()
    last_name = serializers.SerializerMethodField()
    username = serializers.SerializerMethodField()
    user_id = serializers.UUIDField(source='financial_id', read_only=True)
    id = serializers.UUIDField(source='financial_id', read_only=True)
    mobile = serializers.CharField(source='phone', read_only=True)
    
    class Meta:
        model = FinancialDetails
        fields = ['id', 'user_id', 'email', 'password', 'password2', 'full_name', 'first_name', 'last_name', 'username', 'phone', 'mobile',
                  'address', 'date_of_birth', 'gender', 'school_id']
        extra_kwargs = {
            'password': {'write_only': True},
            'date_of_birth': {'required': False, 'allow_null': True},
        }

    # Writable fields only (avoid 400 from extra/unknown keys in request)
    _WRITABLE_FIELD_NAMES = {'email', 'password', 'password2', 'full_name', 'phone', 'address', 'date_of_birth', 'gender'}

    def to_internal_value(self, data):
        """Convert empty strings to None for optional fields; keep only writable fields to avoid extra-key errors."""
        if not isinstance(data, dict):
            return super().to_internal_value(data)
        data = dict(data)
        # Normalize keys: accept snake_case and lowercase (e.g. dateofbirth -> date_of_birth)
        key_aliases = {
            'dateofbirth': 'date_of_birth', 'fullname': 'full_name', 'password2': 'password2',
        }
        normalized = {}
        for k, v in data.items():
            key_lower = k.lower().replace('-', '_') if isinstance(k, str) else k
            target = key_aliases.get(key_lower, key_lower)
            if target in self._WRITABLE_FIELD_NAMES:
                normalized[target] = v
        if normalized.get('date_of_birth') == '':
            normalized['date_of_birth'] = None
        if normalized.get('gender') == '':
            normalized['gender'] = None
        return super().to_internal_value(normalized)

    def get_first_name(self, obj):
        if not obj.full_name:
            return ""
        return obj.full_name.split(' ', 1)[0]

    def get_last_name(self, obj):
        if not obj.full_name:
            return ""
        name_parts = obj.full_name.split(' ', 1)
        return name_parts[1] if len(name_parts) > 1 else ""

    def get_username(self, obj):
        if not obj.email:
            return "Unknown"
        return obj.email.split('@')[0]
    
    def validate_email(self, value):
        """Check if email already exists (exclude current instance on update)"""
        qs = FinancialDetails.objects.filter(email=value)
        if self.instance:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError("A financial user with this email already exists. Please use a different email address.")
        return value

    def validate_date_of_birth(self, value):
        """Allow null/empty for optional date."""
        if value is None:
            return None
        if isinstance(value, str) and value.strip() == '':
            return None
        return value

    def validate_phone(self, value):
        """Validate Indian mobile: country code +91, 10 digits, starting with 6, 7, 8, or 9."""
        if value is None or (isinstance(value, str) and not value.strip()):
            raise serializers.ValidationError("Mobile number is required.")
        raw = value.strip().replace(' ', '').replace('-', '')
        if raw.startswith('+91'):
            raw = raw[3:].lstrip()
        elif raw.startswith('91') and len(raw) > 10:
            raw = raw[2:].lstrip()
        if not raw.isdigit():
            raise serializers.ValidationError("Mobile number must contain only digits.")
        if len(raw) != 10:
            raise serializers.ValidationError("Mobile number must be 10 digits (with country code +91).")
        if raw[0] not in ('6', '7', '8', '9'):
            raise serializers.ValidationError("Mobile number must start with 6, 7, 8, or 9.")
        return '+91' + raw
    
    def validate(self, attrs):
        if 'password' in attrs and 'password2' in attrs and attrs['password'] != attrs['password2']:
            raise serializers.ValidationError({"password": "Password fields didn't match."})
        return attrs
    
    def create(self, validated_data):
        validated_data.pop('password2')
        password = validated_data.pop('password')
        
        # Extract data for both tables
        email = validated_data.get('email')
        full_name = validated_data.get('full_name', '')
        school_id = validated_data.get('school_id')
        
        # Split full_name into first_name and last_name
        name_parts = full_name.split(' ', 1)
        first_name = name_parts[0] if name_parts else ''
        last_name = name_parts[1] if len(name_parts) > 1 else ''
        
        # Generate username from email; ensure uniqueness to avoid duplicate key
        from .models import User, Role
        
        username = email.split('@')[0]
        if User.objects.filter(username=username).exists():
            raise serializers.ValidationError({
                'username': 'A user with this username already exists. Please use an email with a different prefix (e.g. vamshi.school@example.com instead of vamshi@example.com).'
            })

        # 1. Create entry in users table with financial role
        # Get or create financial role
        financial_role, _ = Role.objects.get_or_create(
            name='financial',
            defaults={'description': 'Financial Staff'}
        )

        try:
            user = User.objects.create_user(
                email=email,
                username=username,
                password=None,  # Auto-generates 6-digit PIN
                first_name=first_name,
                last_name=last_name,
                mobile=validated_data.get('phone', ''),
                address=validated_data.get('address', ''),
                date_of_birth=validated_data.get('date_of_birth'),
                gender=validated_data.get('gender', ''),
            )
        except IntegrityError as e:
            if 'username' in str(e) or 'users_username_key' in str(e):
                raise serializers.ValidationError({
                    'username': 'This username is already taken. Please use a different email (username is derived from the part before @).'
                })
            if 'email' in str(e):
                raise serializers.ValidationError({
                    'email': 'A user with this email already exists.'
                })
            raise
        
        # Set role and school_id on User (so both User and FinancialDetails get school_id)
        user.role = financial_role
        if school_id:
            User.objects.filter(pk=user.pk).update(school_id=school_id)
            user.refresh_from_db()
        # validated_data still has school_id for FinancialDetails below
        
        # Set the actual password
        if len(password) == 6 and password.isdigit():
            user.password_hash = password
            user.set_password(password)
            user.save()
        else:
            user.set_new_password(password)
        
        # 2. Create entry in financial_details table
        financial_detail = FinancialDetails(**validated_data)
        financial_detail.password = make_password(password)
        financial_detail.save()
        
        return financial_detail


class UserRegistrationSerializer(serializers.ModelSerializer):
    """Serializer for user registration"""
    password = serializers.CharField(
        write_only=True,
        required=True,
        validators=[validate_password]
    )
    password2 = serializers.CharField(write_only=True, required=True)
    role = serializers.CharField(write_only=True, required=False)
    school_id = serializers.CharField(required=False)
    
    class Meta:
        model = User
        fields = ['username', 'email', 'password', 'password2', 'mobile', 'address', 'date_of_birth', 'gender', 'role', 'first_name', 'last_name', 'school_id']
        extra_kwargs = {
            'email': {'required': True},
            'username': {'required': True},
        }
    
    def validate_email(self, value):
        """Check if email already exists"""
        if User.objects.filter(email=value).exists():
            raise serializers.ValidationError("A user with this email already exists. Please use a different email address.")
        return value
    
    def validate_username(self, value):
        """Check if username already exists"""
        if User.objects.filter(username=value).exists():
            raise serializers.ValidationError("This username is already taken. Please use a different username.")
        return value
    
    def validate(self, attrs):
        if attrs['password'] != attrs['password2']:
            raise serializers.ValidationError({"password": "Password fields didn't match."})
        return attrs
    
    def create(self, validated_data):
        validated_data.pop('password2')
        role_name = validated_data.pop('role', None)
        password = validated_data.pop('password')
        
        # Create user with temporary PIN first (internal requirement)
        # We pass password=None so create_user generates a 6-digit PIN
        user = User.objects.create_user(
            password=None,
            **validated_data
        )
        
        # Check if the provided password is a 6-digit PIN or a real password
        if len(password) == 6 and password.isdigit():
             # It's a PIN (though validate_password might have complained, but if it passed...)
             user.password_hash = password
             user.set_password(password)
             user.save()
        else:
             # It's a real password, set it properly
             user.set_new_password(password)
        
        if role_name:
            try:
                role = Role.objects.get(name=role_name)
                user.role = role
                user.save()
            except Role.DoesNotExist:
                pass
        
        return user


class UserLoginSerializer(serializers.Serializer):
    """Serializer for user login"""
    email = serializers.EmailField(required=True)
    password = serializers.CharField(write_only=True, required=True)
    role = serializers.CharField(required=False)
    
    def validate(self, attrs):
        email = attrs.get('email')
        password = attrs.get('password')
        role = attrs.get('role')
        
        if email and password:
            user = authenticate(username=email, password=password)
            
            if not user:
                raise serializers.ValidationError('Invalid email or password.')
            
            if not user.is_active:
                raise serializers.ValidationError('User account is disabled.')
            
            # Note: Role validation is handled in the view (role_login) for role-specific logins
            # This allows the view to provide more detailed error messages about role mismatches
            
            attrs['user'] = user
            return attrs
        else:
            raise serializers.ValidationError('Must include "email" and "password".')


class UserSerializer(serializers.ModelSerializer):
    """Serializer for User model"""
    role = RoleSerializer(read_only=True, allow_null=True)
    role_name = serializers.SerializerMethodField()
    
    class Meta:
        model = User
        fields = [
            'user_id', 'username', 'email', 'first_name', 'last_name',
            'mobile', 'address', 'date_of_birth', 'gender', 'role', 'role_name', 'is_active',
            'created_at', 'updated_at', 'profile_photo_id', 'has_custom_password', 'updated_password'
        ]
        read_only_fields = ['user_id', 'created_at', 'updated_at', 'updated_password']
    
    def get_role_name(self, obj):
        """Get role name from the User model property"""
        try:
            return obj.role_name
        except Exception:
            return None


class ChangePasswordSerializer(serializers.Serializer):
    """Serializer for changing password"""
    old_password = serializers.CharField(required=True)
    new_password = serializers.CharField(
        required=True,
        validators=[validate_password]
    )
    new_password2 = serializers.CharField(required=True)
    
    def validate(self, attrs):
        if attrs['new_password'] != attrs['new_password2']:
            raise serializers.ValidationError({"new_password": "Password fields didn't match."})
        return attrs


class CreatePasswordSerializer(serializers.Serializer):
    """Serializer for creating user password (first time)"""
    password = serializers.CharField(
        required=True,
        write_only=True,
        validators=[validate_password],
        help_text='New password'
    )
    password2 = serializers.CharField(
        required=True,
        write_only=True,
        help_text='Confirm new password'
    )
    
    def validate(self, attrs):
        if attrs['password'] != attrs['password2']:
            raise serializers.ValidationError({"password": "Password fields didn't match."})
        return attrs

