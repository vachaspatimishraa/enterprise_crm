import {
  Body,
  Controller,
  Get,
  Headers,
  Param,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CallDirection } from '@prisma/client';
import { IsDateString, IsEnum, IsNumber, IsOptional, IsString } from 'class-validator';
import { AuthUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CallingService } from './calling.service';

class RecordActivityDto {
  @IsString() leadId!: string;
  @IsString() outcome!: string;
  @IsOptional() @IsEnum(CallDirection) direction?: CallDirection;
  @IsOptional() @IsNumber() durationSeconds?: number;
  @IsOptional() @IsString() notes?: string;
  @IsOptional() @IsString() recordingUrl?: string;
  @IsOptional() @IsString() providerCallId?: string;
  @IsOptional() @IsDateString() rescheduleAt?: string;
}

class CreateFollowUpDto {
  @IsString() leadId!: string;
  @IsString() sourceCallActivityId!: string;
  @IsDateString() scheduledAt!: string;
}

class RescheduleFollowUpDto {
  @IsDateString() scheduledAt!: string;
}

@ApiTags('Calling & Follow-ups')
@Controller('calling')
export class CallingController {
  constructor(private readonly callingService: CallingService) {}

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Get('activities')
  getActivities(
    @Req() req: { user: AuthUser },
    @Query('leadId') leadId: string,
  ) {
    return this.callingService.getActivitiesForLead(req.user, leadId);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Get('activities/scheduled')
  getScheduled(
    @Req() req: { user: AuthUser },
    @Query('leadIds') leadIdsCsv = '',
  ) {
    const ids = leadIdsCsv
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    return this.callingService.getScheduledActivities(req.user, ids);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Post('activities')
  recordActivity(
    @Req() req: { user: AuthUser },
    @Body() dto: RecordActivityDto,
  ) {
    return this.callingService.recordActivity(req.user, dto);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Post('follow-ups')
  createFollowUp(
    @Req() req: { user: AuthUser },
    @Body() dto: CreateFollowUpDto,
  ) {
    return this.callingService.createFollowUp(req.user, dto);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Get('follow-ups')
  getFollowUps(
    @Req() req: { user: AuthUser },
    @Query('leadIds') leadIdsCsv = '',
  ) {
    const ids = leadIdsCsv
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    return this.callingService.getFollowUps(req.user, ids);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Get('follow-ups/:id')
  getFollowUp(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.callingService.getFollowUpById(req.user, id);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Patch('follow-ups/:id/complete')
  completeFollowUp(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.callingService.completeFollowUp(req.user, id);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Patch('follow-ups/:id/cancel')
  cancelFollowUp(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.callingService.cancelFollowUp(req.user, id);
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Patch('follow-ups/:id/reschedule')
  rescheduleFollowUp(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: RescheduleFollowUpDto,
  ) {
    return this.callingService.rescheduleFollowUp(
      req.user,
      id,
      dto.scheduledAt,
    );
  }

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Get('follow-ups/:id/events')
  getFollowUpEvents(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.callingService.getFollowUpEvents(req.user, id);
  }

  @Post('webhook')
  webhook(
    @Body() body: Record<string, any>,
    @Headers('x-tve-signature') signature?: string,
  ) {
    this.callingService.verifyWebhookSignature(JSON.stringify(body), signature);
    return { received: true };
  }
}
