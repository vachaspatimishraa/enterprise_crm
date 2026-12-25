import {
  Body,
  Controller,
  Get,
  Post,
  Query,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsOptional, IsString, Length, MinLength } from 'class-validator';
import { AuthService } from './auth.service';
import { AuthUser } from './auth.types';
import { JwtAuthGuard } from './jwt-auth.guard';

const REFRESH_COOKIE = 'tve_refresh_token';

function cookieOptions() {
  const isProd = process.env.NODE_ENV === 'production';
  return {
    httpOnly: true,
    secure: isProd,
    sameSite: (isProd ? 'none' : 'lax') as 'none' | 'lax',
    maxAge: 7 * 24 * 60 * 60 * 1000,
    path: '/api/v1/auth',
  };
}

class LoginDto {
  @IsOptional()
  @IsString()
  orgSlug?: string;

  @IsString()
  identifier!: string;

  @IsString()
  @MinLength(6)
  password!: string;
}

class RefreshDto {
  @IsOptional()
  @IsString()
  refreshToken?: string;
}

class LogoutDto {
  @IsOptional()
  @IsString()
  refreshToken?: string;
}

class ChangePasswordDto {
  @IsString()
  @MinLength(6)
  currentPassword!: string;

  @IsString()
  @MinLength(8)
  newPassword!: string;
}

class SendOtpDto {
  @IsOptional()
  @IsString()
  orgSlug?: string;

  @IsString()
  identifier!: string;
}

class VerifyOtpDto {
  @IsOptional()
  @IsString()
  orgSlug?: string;

  @IsString()
  identifier!: string;

  @IsString()
  @Length(6, 6)
  otpCode!: string;
}

class ResetWithOtpDto {
  @IsOptional()
  @IsString()
  orgSlug?: string;

  @IsString()
  identifier!: string;

  @IsString()
  @Length(6, 6)
  otpCode!: string;

  @IsString()
  @MinLength(8)
  newPassword!: string;
}

@ApiTags('Auth & Directory')
@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('login')
  async login(@Body() dto: LoginDto, @Res({ passthrough: true }) res: any) {
    const result = await this.authService.login(
      dto.identifier,
      dto.password,
      dto.orgSlug,
    );
    res.cookie(REFRESH_COOKIE, result.refreshToken, cookieOptions());
    return result;
  }

  @Post('refresh')
  async refresh(
    @Body() dto: RefreshDto,
    @Req() req: any,
    @Res({ passthrough: true }) res: any,
  ) {
    const cookieToken = req.headers?.cookie
      ?.split(';')
      .map((s: string) => s.trim())
      .find((s: string) => s.startsWith(`${REFRESH_COOKIE}=`))
      ?.slice(REFRESH_COOKIE.length + 1);
    const token = dto.refreshToken || cookieToken || '';
    const result = await this.authService.refresh(token);
    res.cookie(REFRESH_COOKIE, result.refreshToken, cookieOptions());
    return result;
  }

  @Post('logout')
  async logout(@Body() dto: LogoutDto, @Res({ passthrough: true }) res: any) {
    res.clearCookie(REFRESH_COOKIE, { path: '/api/v1/auth' });
    return this.authService.logout(dto.refreshToken);
  }

  @Post('forgot-password/otp')
  sendOtp(@Body() dto: SendOtpDto) {
    return this.authService.sendPasswordResetOtp(dto.identifier, dto.orgSlug);
  }

  @Post('forgot-password/verify')
  verifyOtp(@Body() dto: VerifyOtpDto) {
    return this.authService.verifyPasswordResetOtp(
      dto.identifier,
      dto.otpCode,
      dto.orgSlug,
    );
  }

  @Post('forgot-password/reset')
  resetWithOtp(@Body() dto: ResetWithOtpDto) {
    return this.authService.completePasswordResetWithOtp(
      dto.identifier,
      dto.otpCode,
      dto.newPassword,
      dto.orgSlug,
    );
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Post('change-password')
  changePassword(
    @Req() req: { user: AuthUser },
    @Body() dto: ChangePasswordDto,
  ) {
    return this.authService.changePassword(
      req.user,
      dto.currentPassword,
      dto.newPassword,
    );
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Get('me')
  me(@Req() req: { user: AuthUser }) {
    return req.user;
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Get('employees')
  employees(@Req() req: { user: AuthUser }, @Query('search') search?: string) {
    return this.authService.listEmployees(req.user.orgId, search);
  }
}
