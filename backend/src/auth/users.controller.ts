import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { UserRole } from '@prisma/client';
import {
  IsArray,
  IsBoolean,
  IsEmail,
  IsEnum,
  IsOptional,
  IsString,
  MinLength,
} from 'class-validator';
import { AuthService } from './auth.service';
import { AuthUser } from './auth.types';
import { JwtAuthGuard } from './jwt-auth.guard';

class CreateUserDto {
  @IsOptional() @IsString() userId?: string;
  @IsEmail() email!: string;
  @IsString() fullName!: string;
  @IsOptional() @IsString() phone?: string;
  @IsOptional() @IsString() department?: string;
  @IsOptional() @IsEnum(UserRole) role?: UserRole;
  @IsOptional() @IsArray() @IsString({ each: true }) modules?: string[];
  @IsOptional() @IsArray() @IsString({ each: true }) permissions?: string[];
  @IsString() @MinLength(6) temporaryPassword!: string;
}

class UpdateUserDto {
  @IsOptional() @IsString() fullName?: string;
  @IsOptional() @IsString() phone?: string;
  @IsOptional() @IsString() department?: string;
  @IsOptional() @IsEnum(UserRole) role?: UserRole;
  @IsOptional() @IsArray() @IsString({ each: true }) modules?: string[];
  @IsOptional() @IsArray() @IsString({ each: true }) permissions?: string[];
}

class SetStatusDto {
  @IsBoolean() isActive!: boolean;
}

class ResetPasswordDto {
  @IsString() @MinLength(6) newPassword!: string;
}

@ApiTags('Users & Access')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('users')
export class UsersController {
  constructor(private readonly authService: AuthService) {}

  @Get()
  list(@Req() req: { user: AuthUser }) {
    return this.authService.listUsers(req.user);
  }

  @Get(':id')
  getOne(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.authService.getUserById(req.user, id);
  }

  @Post()
  create(@Req() req: { user: AuthUser }, @Body() dto: CreateUserDto) {
    return this.authService.createUser(req.user, dto);
  }

  @Patch(':id')
  update(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: UpdateUserDto,
  ) {
    return this.authService.updateUser(req.user, id, dto);
  }

  @Patch(':id/status')
  setStatus(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: SetStatusDto,
  ) {
    return this.authService.setUserStatus(req.user, id, dto.isActive);
  }

  @Post(':id/reset-password')
  resetPassword(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: ResetPasswordDto,
  ) {
    return this.authService.adminResetPassword(req.user, id, dto.newPassword);
  }

  @Delete(':id')
  remove(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.authService.deleteUser(req.user, id);
  }
}
