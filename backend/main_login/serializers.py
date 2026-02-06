"""
Serializers for main_login app
"""
from rest_framework import serializers
from django.contrib.auth import authenticate
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.hashers import make_password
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
            'password': {'write_only': True}
        }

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
        """Check if email already exists"""
        if FinancialDetails.objects.filter(email=value).exists():
            raise serializers.ValidationError("A financial user with this email already exists. Please use a different email address.")
        return value
    
    def validate(self, attrs):
        if attrs['password'] != attrs['password2']:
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
        
        # Generate username from email
        username = email.split('@')[0]
        
        # 1. Create entry in users table with financial role
        from .models import User, Role
        
        # Get or create financial role
        financial_role, _ = Role.objects.get_or_create(
            name='financial',
            defaults={'description': 'Financial Staff'}
        )
        
        # Create user with temporary PIN first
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
        
        # Set role and school_id
        user.role = financial_role
        if school_id:
            User.objects.filter(pk=user.pk).update(school_id=school_id)
            user.refresh_from_db()
        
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

