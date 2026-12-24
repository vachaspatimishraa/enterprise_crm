import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import {
  IsBoolean,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  Min,
  Max,
} from 'class-validator';
import { AuthUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { AttendanceService } from './attendance.service';

class PunchDto {
  @IsIn(['IN', 'OUT']) type!: 'IN' | 'OUT';
  @IsNumber() latitude!: number;
  @IsNumber() longitude!: number;
  @IsOptional() @IsBoolean() isMockLocation?: boolean;
}

class UpdatePolicyDto {
  @IsOptional() @IsString() officeName?: string;
  @IsOptional() @IsNumber() officeLat?: number;
  @IsOptional() @IsNumber() officeLng?: number;
  @IsOptional() @IsNumber() @Min(20) @Max(5000) geofenceRadiusMeters?: number;
  @IsOptional() @IsString() timeZone?: string;
  @IsOptional() @IsNumber() @Min(0) @Max(1439) punchInStartMinutes?: number;
  @IsOptional() @IsNumber() @Min(0) @Max(1439) punchInEndMinutes?: number;
  @IsOptional() @IsNumber() @Min(0) @Max(1439) punchOutStartMinutes?: number;
  @IsOptional() @IsNumber() @Min(0) @Max(1439) punchOutEndMinutes?: number;
}

class RequestLeaveDto {
  @IsString() leaveType!: string;
  @IsString() startDate!: string;
  @IsString() endDate!: string;
  @IsString() reason!: string;
}

class LeaveDecisionDto {
  @IsIn(['APPROVED', 'REJECTED']) decision!: 'APPROVED' | 'REJECTED';
  @IsOptional() @IsString() reviewNote?: string;
}

@ApiTags('Attendance & Leave')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('attendance')
export class AttendanceController {
  constructor(private readonly attendanceService: AttendanceService) {}

  @Get('policy')
  getPolicy(@Req() req: { user: AuthUser }) {
    return this.attendanceService.getPolicy(req.user.orgId);
  }

  @Patch('policy')
  updatePolicy(@Req() req: { user: AuthUser }, @Body() dto: UpdatePolicyDto) {
    return this.attendanceService.updatePolicy(req.user, dto);
  }

  @Post('punch')
  punch(@Req() req: { user: AuthUser }, @Body() dto: PunchDto) {
    return this.attendanceService.punch(req.user, dto);
  }

  @Get('me')
  myAttendance(
    @Req() req: { user: AuthUser },
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    return this.attendanceService.getMyAttendance(req.user, from, to);
  }

  @Post('leaves')
  requestLeave(@Req() req: { user: AuthUser }, @Body() dto: RequestLeaveDto) {
    return this.attendanceService.requestLeave(req.user, dto);
  }

  @Get('leaves/me')
  myLeaves(@Req() req: { user: AuthUser }) {
    return this.attendanceService.getMyLeaves(req.user);
  }

  @Get('leaves/pending')
  pendingLeaves(@Req() req: { user: AuthUser }) {
    return this.attendanceService.getPendingLeaves(req.user);
  }

  @Patch('leaves/:id/decision')
  decideLeave(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: LeaveDecisionDto,
  ) {
    return this.attendanceService.decideLeave(
      req.user,
      id,
      dto.decision,
      dto.reviewNote,
    );
  }
}
