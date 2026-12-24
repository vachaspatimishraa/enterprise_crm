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
import { IsOptional, IsString } from 'class-validator';
import { AuthUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { NotificationsService } from './notifications.service';

class SendMessageDto {
  @IsString() recipientUserId!: string;
  @IsOptional() @IsString() title?: string;
  @IsString() body!: string;
}

@ApiTags('Notifications')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notificationsService: NotificationsService) {}

  @Get()
  list(
    @Req() req: { user: AuthUser },
    @Query('unreadOnly') unreadOnly?: string,
    @Query('since') since?: string,
  ) {
    return this.notificationsService.list(
      req.user,
      unreadOnly === 'true',
      since,
    );
  }

  @Get('unread-count')
  unreadCount(@Req() req: { user: AuthUser }) {
    return this.notificationsService.unreadCount(req.user);
  }

  @Patch(':id/read')
  markRead(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.notificationsService.markRead(req.user, id);
  }

  @Patch('read-all')
  markAllRead(@Req() req: { user: AuthUser }) {
    return this.notificationsService.markAllRead(req.user);
  }

  @Post('send')
  send(@Req() req: { user: AuthUser }, @Body() dto: SendMessageDto) {
    return this.notificationsService.sendMessage(req.user, dto);
  }
}
